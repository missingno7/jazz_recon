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
  - **STRICT EXACT** — raw bytes identical, relocation sites/types/imports identical, every internal target
    numerically identical (segment number and offset) **and** of established identity (below).
  - **RELOCATION EQUIVALENT** — as STRICT EXACT, but some internal targets equal only after mapping through a
    verified binding (e.g. the harness's System sits in another segment than the oracle's).
  - **PARTIAL** — raw bytes and relocation shape identical, some internal target without established identity
    (unbound, or numerically equal but pointing at a stub / unproven range: "identity unproven").
  - *Established identity* of an internal relocation target (tools/compare.py, since 2026-12-09):
    (1) inside the claimed range at the same relative position; (2) the auto data segment (DGROUP) at the same
    offset; (3) inside a binding verified **in the same build**: an explicit `Binding` or proof `peer` whose
    built range is byte- and relocation-shape-identical to its oracle range, or a content binding (whole
    routine to the next entry evidence, byte-identical except near-call displacements to identical routines,
    unique in the oracle segment). Numeric equality alone never counts; contradictory bindings fail the
    range. Movable-entry targets are never resolved (Jazz has none). Near transfers (E8 call / E9 jmp rel16)
    that leave the claimed range follow the same rule (since 2026-12-09, skeleton design): their raw bytes are
    equal, but the target is established only inside a verified binding/peer; a harness stub at the oracle
    entry never is (the caller's bytes depend on the stub's declaration). Fixtures: tools/selftest_compare.py
    (run by every default `verify.py`).
  - *Assumptions*: DS operand offsets inside a range are raw bytes, equal because the harness anchors data at
    the oracle offsets; which variable lives there is a placement claim checked finally by the full build
    (`verify.py --full`). Per-range classes never imply whole-program identity.
  - **RECONSTRUCTED** — behaviour/structure understood, bytes not identical.
  - **UNKNOWN** — not understood.  **ORIGINAL DATA** — untouched source asset (not counted as code).
- `category`: `application`, `masi` (Jensen's MASI unit + object), `rtl`, `third-party`, `data`, `padding`.
  `rtl` rows are stock Borland code and never count as reconstructed Jazz code.
- Ported from `D:\Prog	602_recon` (same compiler family); tools `compare.py`, `harness.py`, `proofkit.py`,
  `verify.py`, `bpc.py`, `ne.py`, `oracle.py` keep that project's semantics. Jazz changes: oracle and pins,
  BP 7.01 `TPP.TPL` (config/toolchain.json `tpl`), STOCK = System seg 10 / Crt seg 9, harness keys
  `main_attributes` / `pad_attributes` (Jazz seg 1 is discardable, not FIXED).
- Ranges must not overlap across ledgers.
