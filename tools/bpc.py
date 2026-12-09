"""Run the pinned Borland Pascal toolchain (BPC 7.0 + BP 7.01 TPP.TPL, doc 06) in an isolated scratch directory.

    python tools/bpc.py SRC.PAS [more files...] [--opt=-GD]   (use -X option style: Git Bash mangles /X) [--out build/x] [--keep]
    python tools/bpc.py --tasm FILE.ASM [--out build/x]

BPC.EXE is a DPMI16 client and runs under DOSBox-X (silent, ~1 s per session); TASM/TPC/BINOBJ
run under MS-DOS Player.  Every tool hash is checked against config/toolchain.json first.

Library use:
    res = compile_pas(["probes/x/MAIN.PAS", "src/UNIT.PAS"], main="MAIN.PAS", options=["-GD"])
    res.exe, res.map, res.log, res.ok
    run_batch([...])  -> several BPC invocations in one DOSBox session (much cheaper than one each)
"""
from __future__ import annotations

import argparse
import os
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
import uuid
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG = json.loads((ROOT / "config" / "toolchain.json").read_text())
BP = Path(CONFIG["bp70"]["root"])
BUILD = ROOT / "build"
_verified: set[str] = set()


class ToolchainError(RuntimeError):
    pass


def sha256(p: Path) -> str:
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def _check(path: Path, digest: str):
    key = str(path)
    if key in _verified:
        return
    if not path.is_file():
        raise ToolchainError(f"missing tool {path}")
    if sha256(path) != digest:
        raise ToolchainError(f"hash mismatch for {path}")
    _verified.add(key)


def verify_toolchain() -> list[str]:
    errors = []
    for rel, digest in CONFIG["bp70"]["files"].items():
        try:
            _check(BP / rel, digest)
        except ToolchainError as e:
            errors.append(str(e))
    try:
        _check(Path(CONFIG["tpl"]["path"]), CONFIG["tpl"]["sha256"])
    except ToolchainError as e:
        errors.append(str(e))
    for k in ("dosbox", "msdos_player"):
        try:
            _check(Path(CONFIG[k]["path"]), CONFIG[k]["sha256"])
        except ToolchainError as e:
            errors.append(str(e))
    return errors


def _no_window():
    if sys.platform == "win32":
        return {"creationflags": 0x08000000}
    return {}


def scratch_dir(out: Path | None = None) -> Path:
    if out is not None:
        out = Path(out)
        if not out.is_absolute():
            out = ROOT / out
        if out.exists():
            shutil.rmtree(out)
        out.mkdir(parents=True)
        return out.resolve()
    BUILD.mkdir(exist_ok=True)
    d = BUILD / "tmp" / uuid.uuid4().hex[:10]
    d.mkdir(parents=True)
    return d


@dataclass
class Result:
    dir: Path
    ok: bool
    log: str
    exe: Path | None
    map: Path | None


def _stage(work: Path, files):
    for f in files:
        f = Path(f)
        if not f.is_absolute():
            f = ROOT / f
        dst = work / f.name.upper()
        shutil.copy2(f, dst)
        # TPP/OBJ files embed the source time at DOS 2-second resolution; normalise so every backend
        # (and every run) sees the same time stamp and produces identical bytes
        st = dst.stat()
        os.utime(dst, (st.st_atime, st.st_mtime - (st.st_mtime % 2)))


def _stage_bp(work: Path, units=True):
    for rel in ("BIN/BPC.EXE", "BIN/RTM.EXE", "BIN/DPMI16BI.OVL"):
        _check(BP / rel, CONFIG["bp70"]["files"][rel])
        shutil.copy2(BP / rel, work / Path(rel).name)
    tpl = CONFIG["tpl"]  # the 1994 Jazz builds link the BP 7.01 System (doc 06 6.5)
    _check(Path(tpl["path"]), tpl["sha256"])
    shutil.copy2(tpl["path"], work / "TPP.TPL")
    if units:
        for d in CONFIG["bp70"]["unit_dirs"]:
            for f in (BP / d).glob("*.TPP"):
                shutil.copy2(f, work / f.name)


def run_dosbox(work: Path, lines: list[str], timeout=60) -> str:
    """Run DOS batch `lines` with C: mounted on `work`; returns combined captured log."""
    cfg = CONFIG["dosbox"]
    _check(Path(cfg["path"]), cfg["sha256"])
    bat = ["@echo off"] + lines
    if " " in str(work):
        raise ToolchainError(f"DOSBox mount path must not contain spaces: {work}")
    (work / "GO.BAT").write_bytes(("\r\n".join(bat) + "\r\n").encode("latin-1"))
    cmd = [cfg["path"], "-silent", "-nogui", "-nomenu", "-fastlaunch", "-defaultconf",
           "-set", "cpu core=dynamic", "-set", "cpu cycles=max", "-set", "dos xms=true",
           "-c", f"mount c {work}", "-c", "c:", "-c", "GO.BAT", "-c", "exit"]
    subprocess.run(cmd, cwd=work, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                   stdin=subprocess.DEVNULL, timeout=timeout, **_no_window())
    return ""


BACKEND = os.environ.get("JAZZ_BPC_BACKEND", "msdos")  # msdos (default, ~0.08 s) | dosbox (fallback, ~0.9 s)


def compile_pas(files, main: str | None = None, options=(), out=None, units=True, backend=None) -> Result:
    """Compile with BPC -CP. `files` are staged flat into the scratch dir; `main` is the file to compile.

    Backend: MS-DOS Player runs BPC directly (RTM.EXE + DPMI16BI.OVL beside it provide the DPMI host);
    proven byte-identical to DOSBox-X for EXE/MAP/TPP (C:/tools/dos-backends/REPORT.md, and the T6Base
    proof build).  DOSBox-X is used if MS-DOS Player fails to produce a result."""
    work = scratch_dir(out)
    _stage_bp(work, units)
    _stage(work, files)
    main = (main or Path(files[0]).name).upper()
    opts = " ".join(options if any(o.upper() in ("-B", "-M") for o in options) else ["-M", *options])
    log = None
    if (backend or BACKEND) == "msdos":
        try:
            rc, log = run_msdos(work, ["BPC.EXE", "-CP", *opts.split(), main], timeout=60)
            produced = any((work / f"{Path(main).stem}.{x}").is_file() for x in ("EXE", "TPP"))
            if "Error" not in log and (rc != 0 or not produced):
                log = None  # host failure (e.g. only the RTM banner, no output), not a compile error: fall back
        except subprocess.TimeoutExpired:
            log = None
    if log is None:
        run_dosbox(work, [f"BPC.EXE -CP {opts} {main} > BPC.LOG"])
        log = (work / "BPC.LOG").read_text("latin-1") if (work / "BPC.LOG").exists() else ""
    stem = Path(main).stem
    exe = work / f"{stem}.EXE"
    mp = work / f"{stem}.MAP"
    ok = exe.is_file() and "Error" not in log
    return Result(work, ok, log, exe if exe.is_file() else None, mp if mp.is_file() else None)


def run_msdos(work: Path, argv: list[str], timeout=120) -> tuple[int, str]:
    cfg = CONFIG["msdos_player"]
    _check(Path(cfg["path"]), cfg["sha256"])
    p = subprocess.run([cfg["path"], "-e", *argv], cwd=work, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       stdin=subprocess.DEVNULL, timeout=timeout, **_no_window())
    return p.returncode, p.stdout.decode("latin-1", "replace")


def tasm(asm, options=("/ml",), out=None) -> Result:
    work = scratch_dir(out)
    rel = "TASM/TASM.EXE"
    _check(BP / rel, CONFIG["bp70"]["files"][rel])
    shutil.copy2(BP / rel, work / "TASM.EXE")
    _stage(work, [asm])
    name = Path(asm).name.upper()
    rc, log = run_msdos(work, ["TASM.EXE", *options, name])
    obj = work / (Path(name).stem + ".OBJ")
    return Result(work, rc == 0 and obj.is_file(), log, obj if obj.is_file() else None, None)


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="+")
    ap.add_argument("--main")
    ap.add_argument("--opt", action="append", default=[])
    ap.add_argument("--out")
    ap.add_argument("--tasm", action="store_true")
    a = ap.parse_args(argv)
    if a.tasm:
        r = tasm(a.files[0], out=a.out)
    else:
        r = compile_pas(a.files, a.main, a.opt, a.out)
    print(r.log.strip())
    print(f"ok={r.ok} dir={r.dir} exe={r.exe}")
    return 0 if r.ok else 1


if __name__ == "__main__":
    sys.exit(main())
