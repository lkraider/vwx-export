# Public documents

Three Vectorworks documents published under permissive licences, one for each shorter node header that
vwx-export reads (docs/format/nodes.md). `tools/check.sh --only goldens` runs `sections --list` and `decode` on
each and compares the output with the goldens `tests/golden/public-*.txt`.

| file | format token | node header | upstream |
| --- | --- | --- | --- |
| `vw2008-kludgemacor.vwx` | `VW13.0.1` (Vectorworks 2008) | 40 bytes | brudgers/VectorScriptTools |
| `vw2016-marionette-circle.vwx` | `VW21.0.0` (Vectorworks 2016) | 56 bytes | rgm/marionette |
| `vw2019-sqlite3-module.vwx` | `VW23.0.4`, written by `VW24.0.6` (Vectorworks 2019) | 72 bytes | machistore/basics_of_Vectorworks_plugins |

One change from upstream: in each file the 14 bytes at `0x20` to `0x2d`, which hold the licence token of the
installation that wrote it, are set to zero. No other byte differs. `sections` prints the field as an empty
`licence` line.

## Sources

- `vw2008-kludgemacor.vwx`: https://github.com/brudgers/VectorScriptTools, commit
  a08cc2768a9e275aa2f7e2118f19e4a5a4b547f5, `KludgeOmatic/Vectorworks Drawings/KludgeMacor Demo Version.vwx`.
  Licence: the Unlicense, in `LICENSE-Unlicense`.
- `vw2016-marionette-circle.vwx`: https://github.com/rgm/marionette, commit ef6d5a4e75a18d0f63befdab187a90210d4ad53e,
  `1-a-parametric-circle/circle.vwx`. Licence: MIT, copyright 2015 Ryan McCuaig, in `LICENSE-MIT-marionette`.
- `vw2019-sqlite3-module.vwx`: https://github.com/machistore/basics_of_Vectorworks_plugins, commit
  1176613d513864170e41f5b01bc5991ab886e5de, `sqlite3_import_test/test_sqlite3_module.vwx`. Licence: MIT,
  copyright 2023 machi_syo, in `LICENSE-MIT-machistore`.

SHA-256, upstream and as shipped:

    700dcbe8014855eb4f3d9242bfa549330d5c32b74aeb38e7093d6919d41c73c1  upstream    vw2008-kludgemacor.vwx
    d90675fa95ce9e775ea53753729b1b1cb6bd964121ed4d35c343ed57de32efe7  as shipped  vw2008-kludgemacor.vwx
    f405983bdeb29a1138de2c6c56d0091cfa7e09cc6b193916bb4f6d066c7292f6  upstream    vw2016-marionette-circle.vwx
    a6e6c2052082eec8c7a30f3d73dc6d239374089ab420015df05d8134469f7221  as shipped  vw2016-marionette-circle.vwx
    b4f2472a7543da71f5bc8930e1b53c9621cd9b32184e7fba94b4b60dc46412ae  upstream    vw2019-sqlite3-module.vwx
    15608580c89aa2827cf15255746a5179722a49dd4b9e52af2b201a53cef39631  as shipped  vw2019-sqlite3-module.vwx
