# Match ledger format (Jazz)

One file per reconstruction area: `config/ledger/<area>.json`. `python tools/verify.py` re-runs every proof
and fails on any regression or overlapping range.

```json
{
  "area": "main",
  "proof": ["python", "tools/prove_main.py"],
  "entries": [
    {"name": "Jazz main body", "oracle": "1:003E", "length": 56,
     "class": "RELOCATION EQUIVALENT", "category": "application", "source": "src/JAZZ.PAS"}
  ]
}
```

- `proof`: argv run from the project root; rebuilds from source with the pinned toolchain and prints
  `{"results": [{"oracle": "SEG:OFF", "length": N, "class": ...}]}` on stdout (logs to stderr).
  Use `tools/compare.py` (`compare()`) for every result.
- `oracle`: NE segment number (decimal) and hex offset.
- Classes (best first):
  - **STRICT EXACT** — raw bytes identical, relocation sites/types identical, every relocation target
    identical (same segment number and offset). Reached for whole segments when the link layout is reproduced.
  - **RELOCATION EQUIVALENT** — raw bytes identical, relocation sites/types/imports identical, internal targets
    identical after an explicit, recorded binding of built unit placement to oracle unit placement.
  - **PARTIAL** — raw bytes and relocation shape identical, some internal targets not yet bound/proven.
  - **RECONSTRUCTED** — behaviour/structure understood, bytes not identical.
  - **UNKNOWN** — not understood.  **ORIGINAL DATA** — untouched source asset (not counted as code).
- `category`: `application`, `masi` (Jensen's MASI unit + object), `rtl`, `third-party`, `data`, `padding`.
  `rtl` rows are stock Borland code and never count as reconstructed Jazz code.
- Ported from `D:\Prog	602_recon` (same compiler family); tools `compare.py`, `harness.py`, `proofkit.py`,
  `verify.py`, `bpc.py`, `ne.py`, `oracle.py` keep that project's semantics. Jazz changes: oracle and pins,
  BP 7.01 `TPP.TPL` (config/toolchain.json `tpl`), STOCK = System seg 10 / Crt seg 9, harness keys
  `main_attributes` / `pad_attributes` (Jazz seg 1 is discardable, not FIXED).
- Ranges must not overlap across ledgers.
