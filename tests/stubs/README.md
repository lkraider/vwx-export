# Header stubs

Three test files from the skeleton suite of [DROID](https://github.com/digital-preservation/droid), the file-format
identification tool of The National Archives. Each is a few bytes that match one Vectorworks signature in
[PRONOM](https://www.nationalarchives.gov.uk/PRONOM/), the National Archives' registry of file formats. They are not
documents: they hold a file header and nothing after it. `tools/check.sh --only goldens` runs `sections --list` and
`decode` on each and compares the output with the goldens `tests/golden/stub-*.txt`, the committed expected outputs,
which pin what each command reports for a header with no body.

| file | what it holds | upstream file |
| --- | --- | --- |
| `preamble-84.vwx` | VW12.5 header with an 84-byte preamble, 52 bytes | `fmt-450-signature-id-1009.vwx` |
| `vw9.vwx` | pre-2008 layout: `VectorWorks 9` at offset 14, 27 bytes | `fmt-1139-signature-id-1521.vwx` |
| `vw2009.vwx` | VW14.0 header, 52 bytes | `fmt-451-signature-id-705.vwx` |

Source: https://github.com/digital-preservation/droid, folder `droid-core/test-skeletons/fmt/`,
commit 3d0aa6d5c032974e431153da41fa2519f7a57ed2. The files are byte-identical to upstream (SHA-256):

    5ce8f34c401d4f539e9c19e16432aa5f0c9d94174f6e94a122a42a3806fd79b7  preamble-84.vwx
    f3a836ace55624a2eb1b9f290fe6e94dd0976f6954d3f9fc4a121c15372e7a4d  vw9.vwx
    5f46b3bad27c907981101926412521f98c41b2657ba837b17c62f570a65f433e  vw2009.vwx

Licence: BSD-3-Clause, copyright The National Archives. The licence text is in `LICENSE` in
this folder.
