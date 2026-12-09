# Worker contract (shared by every brief)

You are a worker of jazz_recon (D:/Prog/jazz_recon); AGENTS.md applies. Your brief gives your NAME, your scope and
what is already known. Work autonomously until the scope is done or you hit a genuine blocker; never wait for input.
Tokens are the cost, not wall time (a compile is 0.2 s, a harness proof under 1 s): prefer one more measured trial
over long reading, and never print more than you need.

## Setup
1. Your directory is `build/workers/NAME/` (create it). Write nothing outside it. Copy any `src/`, `probes/` or KB
   file you want to change into it under the same name and change the copy.
2. Read **docs/COMPILER.md** (proven compiler/assembler/harness facts and the mismatch triage order) before any
   matching work. Do not re-derive a fact listed there.
3. Start each routine from its capsule: `python tools/capsule.py SEG:OFF [--end HEX] --out build/workers/NAME/cap_SEG_OFF.txt`
   (KB name/signature, extent, far+near callers, callees, DS refs, ports, prior trials, normalised disassembly).
   Read the file instead of exploring with oracle.py/ne.py; use `python tools/oracle.py SEG:OFF --length N --relocs`
   only for what the capsule lacks.
4. Names: `python -P tools/kb.py loc SEG:OFF`, `find TEXT`. Library calls are already named (doc 14).

## Kinds of work
- **Matching** (source that rebuilds bytes): build with the pinned toolchain only (`tools/bpc.py`, `tools/harness.py`,
  TASM via `bpc.run_msdos()` / `bpc.run_dosbox()`), compare with `tools/compare.py` / `tools/proofkit.py`. A proof
  script `prove_<area>.py` in your directory rebuilds from your sources and prints `{"results": [...]}` (see
  tools/prove_library.py, tools/prove_masiasm.py and docs/LEDGER.md); claim only what it reports.
- **Evidence/naming** (no build): deliver data files and KB rows. Every row carries tier and evidence (`Sxx:detail`
  source ids from kb/sources.csv; `S20:<your doc or tool>` for our own analysis). `alt` is `Name(TIER src)`.

## Loop (matching)
- Every trial goes through rdiff with the journal:
  `python tools/rdiff.py BUILT.EXE BSEG:OFF OSEG:OFF LEN --log build/workers/NAME/trials.jsonl --change "what changed"`.
  It prints only differing hunks and one summary line; `REPEAT of trial K` means your change had no effect on the
  bytes — do not explore around it. Never dump whole disassemblies of built and oracle side by side.
- Before compiling, write the hypothesis and its predicted effect in `--change`. Follow the triage order of
  docs/COMPILER.md: layout/neighbour, binding, callee declaration, then the body.
- Effort per routine: a **body** mismatch needs at least 15 logged hypotheses before you call it `blocked`; at most
  ~8 trials in one family (one kind of change) without new evidence, then switch family or stop with the packet
  below. No permutation grids. A blocker **outside the body** that you can show (call target is a harness stub or
  an unreconstructed unit, neighbour/layout cut, DS placement, toolchain limit) is reported at once with its
  evidence: no trials are owed for it.
- Compiler facts you prove (what Pascal/TASM form gives which bytes, by a contrast of two builds) are the most
  valuable output: report them exactly.

## Declarations shared with other units
- Owner = the unit research/data/unitmap.csv assigns the address to (code range or DS const/var block). A foreign
  symbol is declared only by its owner: in `src/` once the owner is reconstructed, before that in a harness-only
  stub named exactly after the owner unit id (`probes/stub/U6_3CD7.PAS` or a spec `stubs` entry), never in an
  ad-hoc unit. Your `uses` clause then stays valid when the owner lands.
- Names, types and signatures of foreign symbols come from `kb/` (`kb.py loc`). If kb/ has none, propose a PROV row
  in your kb_symbols.csv: neutral address names (`W_E44A`, `P_1234`, `Proc6_3B3B`) unless behaviour is proven;
  your reading goes in `note`/`alt`. A nested routine's kb name is its plain identifier (`Blink`, never
  `SlotMenu.Blink`; kb.py check refuses dots); put `nested in SlotMenu (static link)` in the signature. The first landed name wins; renames are the integrator's, done across src/
  and probes/ in one change. Never invent a shared "types" unit: a type is declared by the unit that owns the first
  code/data using it (PROV until evidence), file-format records kept apart from runtime records.
- Near/far, parameter sizes and calling form are byte evidence at every call site: record them as the signature.

## Source form (Pascal where it was Pascal, asm where it was asm)
Matching with asm proves nothing: anything can be matched with asm. Code the compiler produced is matched with
the Pascal that produces it; the source form is decided during matching.
- The capsule's `source form` line gives the hard evidence (`python tools/formcensus.py SEG:OFF` marks it per
  instruction): frameless entry, BP used as data, or an instruction compiled Pascal never produces (COMPILER.md
  BP-FORM). With hard evidence asm is right; choose between an `assembler` routine and an `asm` statement inside
  Pascal by matching (BP-ASMFN; the frame and result slot tell). A `{$L}` TASM object only after the unit init
  (BP-INITEND) or for 386 code (BASM is 286-only; `db 66h` prefixes are the BASM idiom).
- Without hard evidence write Pascal first, using the idioms in COMPILER.md (Port[]/PortW[] compile to in/out,
  Mem[], `mod` to xchg). Use asm only after a Pascal attempt that fails for a stated reason; log it in
  trials.jsonl.
- deliver.json lists every routine whose body holds asm in `"forms"`: `{"routine": NAME, "loc": "SEG:OFF",
  "length": N, "form": "assembler" | "asm statement", "evidence": "hard" | "trial:LINE"}` (LINE = 1-based line of
  trials.jsonl with the failed Pascal attempt). tools/integrate.py refuses a delivery without the rows and
  re-checks "hard" on the oracle.

## Delivery (in build/workers/NAME/)
- `deliver.json`:
  ```json
  {"files": {"src/MASI.PAS": "MASI.PAS", "probes/harness/masi.json": "masi.json", "tools/prove_masi.py": "prove_masi.py"},
   "ledger": {"area": "masi", "proof": ["python", "tools/prove_masi.py"],
              "entries": [{"name": "MASI.LoadPsm", "oracle": "9:280E", "length": 123, "class": "RELOCATION EQUIVALENT",
                           "category": "masi", "source": "src/MASI.PAS"}]},
   "kb": {"symbols": "kb_symbols.csv", "types": "kb_types.csv", "terms": "kb_terms.csv"},
   "data": {"research/data/unitmap.csv": "unitmap.csv"}}
  ```
  Destinations allowed: `src/`, `probes/`, `tools/prove_*.py`, `research/data/`, `docs/notes/`. KB CSVs use the
  headers of `kb/<table>.csv`; they are merged by `tools/kb_merge.py` (curated rows win unless your tier is stronger).
  Paths inside the proof script must be the landed paths (`src/...`, `probes/...`). Check it yourself with
  `python tools/integrate.py build/workers/NAME --dry-run` (validates only; landing is the integrator's).
- Keep `trials.jsonl`; it is how the next worker avoids repeating your trials (capsule.py shows it).
- Final answer (this is the report; a REPORT.md is optional): `STATUS: done | partial | blocked | failed`, then at
  most 25 lines:
  1. what is proven (class, range, proof command) and the files;
  2. compile/assemble count and the **three most useful compiler facts** you proved (for docs/COMPILER.md);
  3. for every routine not finished, one **handoff packet** line:
     `SEG:OFF len | class / first diff +XXXX (instruction) | families tried (n trials, hashes repeat?) |
      best source path | next discriminating experiment`;
  4. proposed shared-file changes (KB kind fixes, docs).
- Disk budget 200 MB; delete scratch builds you no longer need.

## Natural source and reconstruction debt
- Prefer natural, historically plausible Pascal. Investigate unusual constructs before accepting them - artificial
  padding, Gap arrays, redundant declarations, unnatural type conversions: they often mean a wrong type, a missing
  variable, an alignment rule (COMPILER.md BP-CONSTSEC, BP-ALIGNLOC) or a misunderstood unit layout.
- Do not assume the original was clean: unused locals, odd operand order and redundant statements may be genuine.
- A matching-specific construct with no better-supported natural form stays, with a short neutral comment
  (`{ keeps frame size }`, `{ unreferenced DS:092C-0A4B }`). List it in the report and as deliver.json
  `"debt"` rows `{"what", "where", "evidence", "impact": "low|shared-layout|type"}`; the integrator records them in
  docs/DEBT.md. Unexplained padding is provisional reconstruction debt, not resolved structure.
- Effort in proportion to downstream impact: do not spend thousands of tokens on a harmless unused local; do
  investigate suspicious shared data layouts (vars/types other units use) thoroughly.
- Never trade strict matching for cosmetics, and never take byte equality as proof that every declaration is right.
