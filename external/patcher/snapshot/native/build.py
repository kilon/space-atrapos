#!/usr/bin/env python3
"""Builds the game's native code (native/src/*.cpp) -> native/bin/: atrapos.linux.x86_64.so and atrapos.windows.x86_64.dll, both
from here (Linux), with clang and lld alone - no Windows SDK, no godot-cpp. A second or two; nothing to do when current.

    python3 native/build.py            # what's out of date
    python3 native/build.py --force

The game runs without them too (the scripts do the work, slower): scripts/core/native.gd. The library is written beside its
old file and moved over it: a running game keeps the one it has."""
import glob, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sorted(glob.glob(HERE + "/src/*.cpp"))
ALL = SRC + glob.glob(HERE + "/src/*.h") + [os.path.abspath(__file__)]
# (contract off: a multiply and an add never fused - the same bits as the scripts' own arithmetic, on every processor)
FLAGS = ["-std=c++20", "-O3", "-ffp-contract=off", "-fno-math-errno", "-fno-builtin-pow", "-fno-exceptions", "-fno-rtti", "-fno-threadsafe-statics", "-fvisibility=hidden",
         "-fno-stack-protector", "-Wall", "-Wextra", "-Wno-missing-field-initializers"]
# (what it takes from Windows' own C library: every Windows since 7 has it)
MSVCRT = ["floor", "exp", "pow", "sin", "cos", "tan", "atan2", "atan2f", "sinf", "cosf", "acos", "memcmp", "memcpy", "memset", "memmove"]


def run(*cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.stdout or r.stderr:
        print((r.stdout + r.stderr).strip())
    if r.returncode:
        sys.exit("native: %s failed" % cmd[0])


def main():
    os.makedirs(HERE + "/bin", exist_ok=True)
    newest = max(os.path.getmtime(f) for f in ALL)
    linux, windows = HERE + "/bin/atrapos.linux.x86_64.so", HERE + "/bin/atrapos.windows.x86_64.dll"
    todo = [f for f in (linux, windows) if "--force" in sys.argv or not os.path.exists(f) or os.path.getmtime(f) < newest]
    with tempfile.TemporaryDirectory() as t:
        if linux in todo:
            run("clang++", *FLAGS, "-fPIC", "-shared", "-nostdlib++", "-fuse-ld=lld", "-Wl,-z,defs", "-s", *SRC, "-lm", "-lc", "-o", t + "/l")
            os.replace(shutil_copy(t + "/l", linux), linux)
        if windows in todo:
            with open(t + "/m.def", "w") as f:
                f.write("LIBRARY msvcrt.dll\nEXPORTS\n" + "\n".join(MSVCRT) + "\n")
            run("llvm-dlltool", "-m", "i386:x86-64", "-d", t + "/m.def", "-l", t + "/libm_.a")
            objs = []
            for s in SRC:
                o = t + "/" + os.path.basename(s) + ".o"
                run("clang++", "--target=x86_64-w64-mingw32", *FLAGS, "-ffreestanding", "-fbuiltin", "-mno-stack-arg-probe", "-I", HERE + "/src/windows", "-c", s, "-o", o)
                objs.append(o)
            run("ld.lld", "-m", "i386pep", "--shared", "-e", "DllMainCRTStartup", "-s", *objs, t + "/libm_.a", "-o", t + "/w")
            os.replace(shutil_copy(t + "/w", windows), windows)
    print("native: " + (", ".join(os.path.basename(f) + " %d KB" % (os.path.getsize(f) // 1024) for f in todo) or "current"))


def shutil_copy(a, b):
    import shutil
    shutil.copyfile(a, b + ".new")
    os.chmod(b + ".new", 0o755)
    return b + ".new"


if __name__ == "__main__":
    main()
