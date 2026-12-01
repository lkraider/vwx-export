# Fixtures of the complete-export checker

`check.zig`'s tests embed these files (`Fixture` in check.zig). Each fixture `<name>` is a small
synthetic document, built from test helpers rather than taken from a real drawing.

| Files | What they are | How they are made |
|---|---|---|
| `<name>.stream`, 28 | the decoded stream of the synthetic document | **generated**: `zig build fixtures -Dfixtures-out=DIR` runs `../fixture_gen.zig` |
| `<name>.census`, 28 | the census rows of that stream | **generated**, by the same step |
| `<name>.stderr`, 28 | the exporter's report rows for that stream | **recorded** exporter output, kept as written |
| `s.dxf`, `d.dxf`, `n.dxf` | the exporter's DXF for three fixtures | **recorded** exporter output, kept as written |

`sh tools/check.sh --only fixtures` rebuilds the generated files and requires each to equal the committed copy byte
for byte. The recorded files are the checker's input: they show what the export wrote for these streams at one commit,
so a change to the exporter's report format does not change them.
