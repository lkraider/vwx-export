<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Units

## The node stream is in millimetres

Coordinates in the node stream are stored in millimetres, whatever unit the document displays. A reference export in
metres holds the same numbers divided by 1000: in `document.units.m`, the 10 nonzero vertex and dimension
coordinates of the reference DXF are the stored values divided by 1000 to the last bit, and at divisors 1 and 10 none
matches. Directions and ratios
(matrix elements, unit vectors) are not lengths and take no unit factor.

## The document unit block

The document's own unit is in record 1 (container.md), in a block of:

| offset in the block | type | meaning |
| --- | --- | --- |
| `+0x00` | [f64 LE](../FORMAT.md#words-these-pages-use) | units per inch: `0.0254` for metres, `25.4` for millimetres, `1` for inches, `1/12` for feet |
| `+0x08` | f64 LE | an area factor of the display unit |
| `+0x10` | f64 LE | a volume factor of the display unit |
| `+0x18` | u16 | the display format |
| `+0x1a` | string | the unit name |

The block's offset in the file moves with the version, so readers try each candidate and validate it:

| offset | versions |
| --- | --- |
| `0x1ac` | VW23.0.2, VW24.0.0 (every [rosetta](https://github.com/lkraider/vwx-rosetta) source) |
| `0x1a0` | VW23.0.6 |
| `0x190` | VW20, VW21, VW23.0.3 |

A candidate is accepted when its units per inch is a positive finite number and a decodable name of 2 or more
characters follows; a name that agrees with the value is preferred. The name is length-prefixed ASCII (VW20 to
VW23.0.3) or UTF-16LE ending at a NUL (VW23.0.6 and later), at the same offset.

- The name can be a display format rather than a unit: a VW23.0.6 document stores 1.0 (inches) beside the name
  "Feet & Inches".
- The area and volume factors belong to the display unit, not the base unit: an inches document stores 1/144 and
  1/1728 (square and cubic feet), a millimetres document 0.0254² and 0.0254³. They do not follow from units per
  inch and do not validate it.

## The export unit is a separate setting

A DWG or DXF export has its own unit option, which the document does not store: a document in millimetres
has a reference DWG in centimetres. So the document unit is a good default for an export, not a fact about every
export of it. `vwx-export dxf --unit=` overrides it, and `$INSUNITS` is written from the unit used.

Sources: `findUnitBlock` and `readUnitName` in `src/vwx_container.zig`; `Unit` in `src/main.zig`.
