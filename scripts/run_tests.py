"""Simulate every built image on the CPU (Icarus Verilog) and write a report.

    python3 scripts/build_sw.py     # once: compile tests and programs
    python3 scripts/run_tests.py    # simulate everything; exit code 1 if anything fails
    python3 scripts/run_tests.py --only rv32ui-add hello
"""
import argparse
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
RTL = ["rtl/alu.sv", "rtl/regfile.sv", "rtl/decoder.sv", "rtl/core.sv", "rtl/soc.sv",
       "sim/tb_soc.sv"]
RESULT = re.compile(r"RESULT (\w+)(.*)")


def compile_sim() -> Path:
    out = BUILD / "sim.vvp"
    r = subprocess.run(["iverilog", "-g2012", "-Wall", "-Wno-timescale", "-Irtl", "-o", str(out), *RTL],
                       cwd=ROOT, capture_output=True, text=True)
    if r.returncode:
        sys.exit("iverilog failed:\n" + r.stderr)
    return out


def simulate(vvp: Path, hexfile: Path) -> dict:
    t = time.time()
    r = subprocess.run(["vvp", "-n", str(vvp), f"+hex={hexfile}", "+max_cycles=3000000"],
                       capture_output=True, text=True, timeout=600)
    m = RESULT.search(r.stdout)
    info = {"name": hexfile.stem, "status": m.group(1) if m else "NO_RESULT", "detail": m.group(2).strip() if m else "",
            "uart": "\n".join(ln for ln in r.stdout.split("RESULT")[0].splitlines()
                              if not ln.startswith(("WARNING", "VCD"))).strip(),
            "seconds": round(time.time() - t, 2)}
    nums = dict(re.findall(r"(\w+)=(\d+)", info["detail"]))
    info["cycles"] = int(nums.get("cycles", 0))
    info["instret"] = int(nums.get("instret", 0))
    return info


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*")
    a = ap.parse_args()
    vvp = compile_sim()
    images = sorted((BUILD / "tests").glob("*.hex")) + sorted((BUILD / "programs").glob("*.hex"))
    if a.only:
        images = [i for i in images if i.stem in a.only]
    if not images:
        sys.exit("no images: run scripts/build_sw.py first")
    results = [simulate(vvp, h) for h in images]
    tests = [r for r in results if r["name"].startswith("rv32ui-")]
    progs = [r for r in results if not r["name"].startswith("rv32ui-")]
    for r in results:
        print(f"{r['status']:<8} {r['name']:<22} {r['detail']}")
    passed = sum(r["status"] == "PASS" for r in results)
    lines = ["# Simulation report", "",
             f"Simulator: Icarus Verilog. **{sum(r['status'] == 'PASS' for r in tests)}/{len(tests)} official "
             f"rv32ui tests pass**, {sum(r['status'] == 'PASS' for r in progs)}/{len(progs)} C programs pass.", "",
             "## C programs", "", "| Program | Result | Cycles | Instructions | CPI | Console output |",
             "|---|---|---|---|---|---|"]
    for r in progs:
        cpi = f"{r['cycles'] / r['instret']:.2f}" if r["instret"] else "-"
        out = r["uart"].replace("\n", " / ").strip(" /")
        lines.append(f"| {r['name']} | {r['status']} | {r['cycles']:,} | {r['instret']:,} | {cpi} | {out} |")
    lines += ["", "## riscv-tests (rv32ui)", "", "| Test | Result | Test | Result | Test | Result |", "|---|---|---|---|---|---|"]
    for i in range(0, len(tests), 3):
        row = tests[i:i + 3]
        lines.append("| " + " | ".join(f"{r['name'].replace('rv32ui-', '')} | {r['status']}" for r in row) + " |")
    (ROOT / "docs" / "test_report.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"\n{passed}/{len(results)} passed. Report: docs/test_report.md")
    return 0 if passed == len(results) else 1


if __name__ == "__main__":
    sys.exit(main())
