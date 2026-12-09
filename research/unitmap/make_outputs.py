"""Write unitmap.csv, routines.csv and kb_symbols.csv for the HH94 oracle (segs 1-9).
    python research/unitmap/make_outputs.py"""
import csv, sys
sys.path.insert(0, '.')
from units import UNITS, unit_of, firstfit
from analyze import build

from pathlib import Path as _P
OUT = str(_P(__file__).resolve().parents[2] / 'build' / 'unitmap_out')
_P(OUT).mkdir(parents=True, exist_ok=True)
# per unit: init entry, tier/confidence, kind rows (sub-ranges), DS ranges, role note, evidence
INFO = {
 "MAIN":    ("1:0002", "MainBody program (JAZZ.PAS)", "PROVEN", "-", "-", "program block: init calls, then begin..end calling 1:2500 and 2:76C4; Halt", "entry 1:0002; no program procedures (body at segment start)"),
 "U2":      ("2:7AB3", "", "PROVEN", "0010-?", "1678-284F", "menus/options/episode select, endings (ENDING.000, MENUSNG.PSM, PLANET.)", "oversized seg = one unit; one near-call block; init at end; first const DS:0010 and first var DS:1678"),
 "U3":      ("-", "", "PROVEN", "0184-019F?", "2850-2F67", "bonus level (BONUSMAP.0, BONUS.000)", "oversized seg = one unit; one near-call block"),
 "U1A":     ("-", "", "PROVEN", "01B0-01B3?", "2F68-2FEF", "startup/loader: banner, command line, ExitProc/HeapError, SPRITES./FONTS.000/PANEL.000 (1:2500 called by main)", "one near-call block; v1.0/v0.9 put U4A between it and U1B"),
 "U4A":     ("-", "", "STRONG", "-", "-", "four pure far routines (no DS refs) used by U3 and U1A", "v1.0 1:372D-3C3D and v0.9 1:34AD-39BD hold the same four routines in seg 1 while U4 is in seg 4 (not part of U4); one unit because 4:0002 opened seg 4 so the unit is >1042 bytes (only all four together: 1297)"),
 "U4":      ("4:129C", "", "PROVEN", "02B2?", "2FF0-2FFF", "planet screen / NOW APPROACHING, SAVE.", "start = end of U4A; end = end of init 4:129C (4:12CE starts the literal pool of 4:12D6)"),
 "U4B":     ("-", "", "STRONG", "02B5?", "3000-3005", "in-game menu, save/load, slow motion/detail, greetings", "4:2769 calls 4:12D6 back (same unit); vars 3000-3004 lie between U4 and U5 while U4C's lie after U7A"),
 "U5":      ("5:8F79", "", "PROVEN", "02D8-?", "3006-369B", "main game loop, HUD, cheats (BIG GUN, ABRACADABRA ...)", "oversized seg = one unit; one near-call block; init at end"),
 "U6_0994": ("6:0994", "", "PROVEN", "?", "369C-39CB", "sprite drawing: Pascal part + assembler object (386, FS prefix) with 16 draw routines installed as procedure variables by U5", "07B4 calls 0002 back; init 0994-09AE (inline 'fucking rejects' data); object 09AF-2221 uses the unit's vars 369E-36B0"),
 "U7A":     ("-", "", "PROVEN", "0702-0767", "39CC-3B85", "text/page renderer (NPAGE, CPAGE, SCORE, PICK1-4)", "one near/back-call block; v1.0 has the keyboard unit elsewhere so 7:3250 is not part of it"),
 "U4C":     ("-", "", "STRONG", "0768?", "3B86-3B8B", "(E45A-E460 user) unknown", "one near-call block; vars 3B86-3B88 between U7A and U8"),
 "U8":      ("-", "", "STRONG", "-", "3B8C-3DCB", "large event/actor logic with jump table (8:4885)", "oversized seg = one unit under first fit"),
 "U9":      ("-", "", "STRONG", "-", "-", "actor/sprite helpers called by U5/U8 (9:0002 x110)", "9:1442 and 9:0D72 call 0002/0056/01C2/03A6/0883 back (same unit)"),
 "U1B":     ("-", "", "PROVEN", "-", "-", "CMAP loader (1:3C1B, called from U5)", "v1.0/v0.9: U4A between U1A and U1B; v0.9 keyboard unit between U1B and timer"),
 "U4D":     ("-", "", "STRONG", "-", "3DCC-3DD3", "three near/far routine pairs (draw variants), 4:3892 used 86x", "v1.0 4:3379-3A19 same routines form one near/back-connected block; first fit: no part <=1042 bytes could be its own unit"),
 "U7_3530": ("7:3530", "", "PROVEN", "0796-0799", "3DD4-3E41", "keyboard: INT 9 ISRs 7:329E/32F5, WaitKey 7:3250", "v1.0 4:3A1A-3CFB holds the same 12 routines in the same order (incl. 7:3250); ends with init"),
 "U1C":     ("-", "", "STRONG", "079A-079B", "3E42-3E5B", "timer: INT 8 ISR 1:3DF7 (Pascal interrupt), install 1:3E82, 1:3F02", "v0.9 4:3A56-3B92 has both parts together in seg 4 (46-byte part alone would have gone to seg 1)"),
 "U7_38A2": ("7:38A2", "", "STRONG", "-", "3E5C-4279", "macro/demo record-playback (MACRO.)", "starts with literal 'MACRO.' after the U7_3530 init; 7:3546/363D use var 3E74 after U7_38A2's 3E5C-3E73 (so not a unit of their own); v0.9/v1.0 keep them adjacent"),
 "U6A":     ("-", "", "HYPOTHESIS", "079C?", "-", "RLE/file decode helpers (6:2222, 6:225B used 36x)", "always directly before U6_2CB1 (v0.9, v1.0, HH94); no call/DS evidence separates them; alternative: head of U6_2CB1"),
 "U6_2CB1": ("6:2CB1", "", "STRONG", "-", "427A-6911", "VGA register helpers (3C4/3CE), palette, misc utilities", "23E9/27EF/28A3/29E8 call 23DB/269F back; ends with init"),
 "U6B":     ("-", "", "STRONG", "0A4C-0A5B", "6912-78A7", "sound/music: SAMPLES\\, SOUNDS.000, PSM songs; calls MASI 36x", "starts after U6_2CB1 init; 3562..38AC call 2CDD..352F back; 38AC-39EF share const 0A5A and vars 7794/7796; end at 39EF is HYPOTHESIS"),
 "U4E":     ("-", "", "STRONG", "0A5C?", "78A8-78C1", "sound driver loader (SOUNDCRD.INF, MDRV000D.MUS)", "parts of 81 and 31 bytes cannot be units (seg 1 had >=154 free); vars 78A8-78C0 just before MASI; starts with literal SOUNDCRD.INF at 3D24"),
 "MASI":    ("9:31D7", "MASI", "PROVEN", "0AAE-0AEF", "78C2-78D3", "Generic MASI Interface Routines v1.14a (unit + {$L} object)", "doc 12"),
 "U6_3CD7": ("6:3CD7", "", "STRONG", "0AF0?-161D", "78D4-F46D", "global game state; file open/read helpers (6:3B77 x179), Fatal error/HELPME", "init clears globals 78D8..; consts after MASI's; start 39F0 HYPOTHESIS (const 12F0 of 39F0/3A10 is after MASI's consts)"),
 "U7B":     ("-", "", "STRONG", "161E-1625", "-", "video mode switch (VGA/text 3), uses Crt vars; parameterless assembler procedures", "starts after U7_38A2 init; ends at Dos objects; 83-byte 38C6 cannot be its own unit"),
 "WinAPI":  ("-", "WinAPI", "PROVEN", "-", "-", "GlobalAllocPtr, GlobalFreePtr (WINAPI.PAS 269/295)", "KB ORIG names (S09)"),
 "Dos":     ("-", "Dos", "PROVEN", "-", "F46E-F46F", "stock Dos unit: objects TIME FIND VECT SPLT ENVS INTR.OBP", "rtlobj.py: each object one exact hit (fixups masked)"),
 "Crt":     ("9:376C", "Crt", "PROVEN", "-", "F470-F483", "stock Crt", "doc 14"),
}
SUB = {  # sub-ranges with their own kind
 "MASI": [(9, 0x21DB, 0x31E8, "masi", "MASI Pascal unit"), (9, 0x31E9, 0x375E, "asm-object", "MASI 1.14a {$L} TASM object")],
 "Crt": [(9, 0x375F, 0x379B, "rtl", "CRT.PAS"), (9, 0x379C, 0x3D99, "rtl", "CRT.OBP")],
 "Dos": [(7, 0x3A78, 0x3AE9, "rtl", "TIME.OBJ"), (7, 0x3AEA, 0x3B65, "rtl", "FIND.OBJ"), (7, 0x3B66, 0x3B90, "rtl", "VECT.OBJ"),
         (7, 0x3B91, 0x3BF4, "rtl", "SPLT.OBJ"), (7, 0x3BF5, 0x3C3F, "rtl", "ENVS.OBJ"), (7, 0x3C40, 0x3CBA, "rtl", "INTR.OBP")],
 "U6_0994": [(6, 0x0002, 0x09AE, "app", "Pascal part incl. init 0994-09AE"), (6, 0x09AF, 0x2221, "asm-object", "assembler object after the init (386 code, FS prefix); STRONG")],
}
CLASS = {"D": "{$C MOVEABLE DEMANDLOAD DISCARDABLE} (default, NE 0x1D10)", "P": "{$C MOVEABLE PRELOAD PERMANENT} (NE 0x0D50)"}

def main():
    place, _ = firstfit()
    rows = []
    for k, (n, rs, c, kd) in enumerate(UNITS):
        init, name, conf, dsc, dsv, role, ev = INFO[n]
        tier = "ORIG" if name in ("Crt", "Dos", "WinAPI") else ("PROV" if n != "MAIN" else "IMPL")
        nm = name or n
        subs = SUB.get(n, [(rs[0][0], rs[0][1], rs[0][2], kd, "")])
        for s, lo, hi, kind, sub in subs:
            rows.append({"seg": s, "start": f"{lo:04X}", "end": f"{hi:04X}", "len": hi - lo + 1, "unit_id": n,
                         "kind": kind, "part": sub, "link_order": k + 1, "init": init, "name": nm, "tier": tier,
                         "confidence": conf, "c_class": CLASS[c], "ds_const": dsc, "ds_var": dsv, "role": role,
                         "evidence": ev})
    for s in range(1, 10):
        rows.append({"seg": s, "start": "0000", "end": "0001", "len": 2, "unit_id": "-", "kind": "header",
                     "part": "segment-number word written by the linker", "link_order": "", "init": "", "name": "",
                     "tier": "", "confidence": "PROVEN", "c_class": "", "ds_const": "", "ds_var": "", "role": "",
                     "evidence": "t602 oracle_structure.py rule; word == segment number"})
    rows.sort(key=lambda r: (r["seg"], int(r["start"], 16)))
    with open(f"{OUT}/unitmap.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    # coverage check
    for s in range(1, 10):
        pos = 0
        for r in [r for r in rows if r["seg"] == s]:
            assert int(r["start"], 16) == pos, (s, r["start"], pos); pos = int(r["end"], 16) + 1
    # routines
    ne, segs, sitemap, far_in, sel_in, R = build()
    rr = []
    for seg in range(1, 10):
        d = segs[seg].data
        es = sorted(e for (s, e) in R if s == seg)
        starts = {}
        for k, e in enumerate(es):
            prev_end = es[k - 1] if k else 2
            if k:
                covered = R[(seg, es[k - 1])]["bytes"]
                last = max([b for b in covered if prev_end <= b < e] or [prev_end - 1]) + 1
                # trailing bytes of the previous span that parse as Pascal strings -> literal pool of e
                p, ok = last, True
                while p < e:
                    L = d[p]
                    if p + 1 + L > e: ok = False; break
                    p += 1 + L
                starts[e] = last if ok and last < e else e
            else:
                starts[e] = e
        for k, e in enumerate(es):
            st = starts[e]
            end = (starts[es[k + 1]] if k + 1 < len(es) else len(d)) - 1
            r = R[(seg, e)]
            u = unit_of(seg, e)
            if (seg, e) == (1, 2):
                r = dict(r, rets=["halt"])
            rr.append({"seg": seg, "start": f"{st:04X}", "entry": f"{e:04X}", "end": f"{end:04X}", "len": end - st + 1,
                       "ret": "/".join(r["rets"]) or "?", "near_far": "far" if "retf" in r["rets"] else ("near" if "ret" in r["rets"] else ("interrupt" if "iret" in r["rets"] else ("program-body" if "halt" in r["rets"] else "?"))),
                       "frame": r["frame"], "far_refs": len(r["far_callers"]),
                       "far_ref_segs": " ".join(str(x) for x in sorted({a for a, b in r["far_callers"]})),
                       "near_callers": len(r["near_callers"]), "unit_id": UNITS[u][0] if u is not None else "?"})
    with open(f"{OUT}/routines.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rr[0].keys())); w.writeheader(); w.writerows(rr)
    # routine starts must not cross unit boundaries
    for x in rr:
        st = int(x["start"], 16); u = unit_of(x["seg"], st)
        if u is None or UNITS[u][0] != x["unit_id"]:
            print("routine/literal pool crosses unit boundary:", x)
    # KB rows
    kb = []
    for k, (n, rs, c, kd) in enumerate(UNITS):
        init, name, conf, dsc, dsv, role, ev = INFO[n]
        if n in ("MASI", "Crt", "MAIN"):
            continue
        s, lo, hi = rs[0]
        tier = "ORIG" if name in ("Dos", "WinAPI") else "PROV"
        evid = ("S09:RTL/DOS.PAS ; S20:unitmap rtlobj placement" if n == "Dos" else
                "S09:RTL/WINAPI.PAS ; S20:unitmap" if n == "WinAPI" else "S20:docs/notes/unitmap.md")
        note = f"{conf}; link #{k+1}; {CLASS[c].split(' (')[0]}; DS const {dsc} var {dsv}; {role}"
        kb.append({"loc": f"{s}:{lo:04X}-{hi:04X}", "kind": "unit", "name": name or n, "unit": "", "signature": "",
                   "tier": tier, "evidence": evid, "alt": "", "note": note})
    with open(f"{OUT}/kb_symbols.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["loc", "kind", "name", "unit", "signature", "tier", "evidence", "alt", "note"])
        w.writeheader(); w.writerows(kb)
    print(len(rows), "unitmap rows,", len(rr), "routines,", len(kb), "kb rows")

if __name__ == '__main__':
    main()
