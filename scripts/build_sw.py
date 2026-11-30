"""Compile the riscv-tests and the C programs into $readmemh images (build/*.hex) with clang/LLVM.

    python scripts/build_sw.py            # everything
Needs clang + ld.lld + llvm-objcopy with the RISC-V target (any recent LLVM). On Windows the default
LLVM install folder is searched automatically.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
TESTS = ROOT / "third_party" / "riscv-tests" / "isa"
SW = ROOT / "sw"
# fence_i needs Zifencei (self-modifying code) and ma_data tests misaligned access: both outside this core's scope.
SKIP = {"fence_i", "ma_data"}
FLAGS = ["--target=riscv32", "-march=rv32i", "-mabi=ilp32", "-nostdlib", "-ffreestanding", "-fuse-ld=lld",
         "-mno-relax", f"-T{SW / 'common' / 'link.ld'}"]


def tool(name: str) -> str:
    found = shutil.which(name)
    if found:
        return found
    for base in (Path(os.environ.get("ProgramFiles", r"C:\Program Files")) / "LLVM" / "bin", Path("/usr/bin")):
        for cand in (base / f"{name}.exe", base / name):
            if cand.exists():
                return str(cand)
    sys.exit(f"{name} not found: install LLVM/clang with the RISC-V target")


def run(cmd: list[str]) -> None:
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"command failed: {' '.join(cmd)}\n{r.stdout}{r.stderr}")


def to_hex(elf: Path, out: Path) -> int:
    binf = elf.with_suffix(".bin")
    run([tool("llvm-objcopy"), "-O", "binary", str(elf), str(binf)])
    data = binf.read_bytes()
    data += b"\0" * (-len(data) % 4)
    words = [int.from_bytes(data[i:i + 4], "little") for i in range(0, len(data), 4)]
    out.write_text("\n".join(f"{w:08x}" for w in words) + "\n")
    binf.unlink()
    return len(data)


def build_tests() -> list[str]:
    names = []
    for src in sorted((TESTS / "rv32ui").glob("*.S")):
        if src.stem in SKIP:
            continue
        elf = BUILD / "tests" / f"rv32ui-{src.stem}.elf"
        run([tool("clang"), *FLAGS, f"-I{SW / 'test_env'}", f"-I{TESTS / 'macros' / 'scalar'}", str(src), "-o", str(elf)])
        to_hex(elf, elf.with_suffix(".hex"))
        names.append(elf.stem)
    return names


def build_programs() -> list[str]:
    names = []
    common = [str(SW / "common" / "crt0.S"), str(SW / "common" / "runtime.c")]
    for src in sorted((SW / "programs").glob("*.c")):
        elf = BUILD / "programs" / f"{src.stem}.elf"
        run([tool("clang"), *FLAGS, "-O2", f"-I{SW / 'common'}", *common, str(src), "-o", str(elf)])
        size = to_hex(elf, elf.with_suffix(".hex"))
        run_dump = subprocess.run([tool("llvm-objdump"), "-d", "--no-show-raw-insn", str(elf)],
                                  capture_output=True, text=True)
        elf.with_suffix(".dis").write_text(run_dump.stdout)
        names.append(f"{src.stem} ({size} bytes)")
    return names


def main() -> int:
    for d in ("tests", "programs"):
        (BUILD / d).mkdir(parents=True, exist_ok=True)
    t = build_tests()
    p = build_programs()
    print(f"built {len(t)} riscv-tests and {len(p)} programs: {', '.join(p)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
