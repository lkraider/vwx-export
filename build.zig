// SPDX-License-Identifier: Apache-2.0
const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});

    // ReleaseFast by default, and `-Doptimize=<mode>` to change it.
    //
    // This is not a preference, it is a measurement: on `decode` of a real
    // document, Debug takes 24.23 ms and ReleaseFast 1.67 ms, a factor of 14.5.
    // Debug is ~2.7 MB of binary against 0.6 MB. Nothing about this
    // tool's behaviour needs a debuggable build to use it, so the default is the
    // one meant to be run, and `-Doptimize=Debug` is the escape hatch when a
    // stack trace is wanted.
    //
    // `standardOptimizeOption` is deliberately not used: it cannot express "release
    // unless told otherwise". With `preferred_optimize_mode` set it returns Debug
    // when no release flag is passed, and it returns the *preferred* mode for any
    // `--release=<mode>`, so `--release=safe` and `--release=small` both silently
    // build ReleaseFast, which is how an earlier measurement of this project
    // mistook three identical binaries for three different modes.
    const optimize_option = b.option(
        std.builtin.OptimizeMode,
        "optimize",
        "Optimization mode (default: ReleaseFast for vwx-export, Debug for the tests)",
    );
    const optimize = optimize_option orelse .ReleaseFast;
    // A release binary is built with `-Dstrip`: without it, the debug information holds the
    // build machine's paths to the sources and the Zig library, and is most of a Linux binary.
    const strip = b.option(bool, "strip", "Leave out debug information (default: the optimize mode's)");

    const exe = b.addExecutable(.{
        .name = "vwx-export",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .strip = strip,
        }),
    });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| run_cmd.addArgs(args);
    const run_step = b.step("run", "Run vwx-export");
    run_step.dependOn(&run_cmd.step);

    // `zig build test` runs the tests of src/main.zig and of every module it imports. Two test
    // suites outside src/ need no data from outside this repository and have their own steps:
    // the complete-export checker and its fixtures, and the raster. The tests build in Debug
    // unless `-Doptimize` says otherwise: Debug keeps Zig's safety checks (overflow, bounds,
    // `unreachable`), which ReleaseFast turns into undefined behaviour, and compiles in seconds
    // where ReleaseFast takes minutes.
    const test_optimize = optimize_option orelse .Debug;
    for ([_][3][]const u8{
        .{ "test", "Run the tests of src/", "src/main.zig" },
        .{ "test-check", "Run the complete-export checker's tests", "tests/m3d-complete-export/check.zig" },
        .{ "test-raster", "Run the raster's tests", "tools/lib/raster/raster.zig" },
    }) |t| {
        const suite = b.addTest(.{ .root_module = b.createModule(.{
            .root_source_file = b.path(t[2]),
            .target = target,
            .optimize = test_optimize,
        }) });
        b.step(t[0], t[1]).dependOn(&b.addRunArtifact(suite).step);
    }
    // raster.zig and check.zig are also command-line programs: tools/lib/raster/raster_build.py
    // builds raster.zig as one on every host, Windows included. Their test steps also compile each
    // for Windows, so a call that Windows lacks fails on any host.
    for ([_][2][]const u8{
        .{ "test-check", "tests/m3d-complete-export/check.zig" },
        .{ "test-raster", "tools/lib/raster/raster.zig" },
    }) |t| {
        const win_exe = b.addExecutable(.{ .name = std.fs.path.stem(t[1]), .root_module = b.createModule(.{
            .root_source_file = b.path(t[1]),
            .target = b.resolveTargetQuery(.{ .cpu_arch = .x86_64, .os_tag = .windows }),
            .optimize = test_optimize,
        }) });
        b.top_level_steps.get(t[0]).?.step.dependOn(&win_exe.step);
    }

    // `zig build fixtures -Dfixtures-out=DIR` writes the fixture streams of
    // tests/m3d-complete-export/fixtures/ into DIR. The generator,
    // tests/m3d-complete-export/fixture_gen.zig, uses the test helpers of src/dxf_read.zig, so it
    // runs appended to a copy of that file, in a copy of src/. src/ itself is not changed, and
    // nothing is read or written unless the option is given.
    const fixtures_step = b.step("fixtures", "Write the fixture streams into -Dfixtures-out=DIR");
    if (b.option([]const u8, "fixtures-out", "Directory that `zig build fixtures` writes into")) |out| {
        const io = b.graph.io;
        const wf = b.addWriteFiles();
        var src = b.build_root.handle.openDir(io, "src", .{ .iterate = true }) catch @panic("src/");
        defer src.close(io);
        var it = src.iterate();
        while (it.next(io) catch @panic("src/")) |e| {
            if (e.kind != .file or std.mem.eql(u8, e.name, "dxf_read.zig")) continue;
            _ = wf.addCopyFile(b.path(b.fmt("src/{s}", .{e.name})), b.fmt("src/{s}", .{e.name}));
        }
        const read = b.build_root.handle.readFileAlloc(io, "src/dxf_read.zig", b.allocator, .unlimited) catch @panic("src/dxf_read.zig");
        const gen = b.build_root.handle.readFileAlloc(io, "tests/m3d-complete-export/fixture_gen.zig", b.allocator, .unlimited) catch @panic("fixture_gen.zig");
        const root = wf.add("src/dxf_read.zig", b.fmt("{s}\n{s}", .{ read, gen }));
        const suite = b.addTest(.{
            .root_module = b.createModule(.{ .root_source_file = root, .target = target, .optimize = test_optimize }),
            .filters = &.{"fixture "},
        });
        const run = b.addRunArtifact(suite);
        run.setCwd(.{ .cwd_relative = out });
        run.has_side_effects = true;
        fixtures_step.dependOn(&run.step);
    }
}
