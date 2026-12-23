#!/usr/bin/env python3
"""Makes the community iOS 9.3 SDK usable for linking armv7 apps.

Removes simulator entries, adds stubs that are missing, and lists the basic C functions (memcpy and friends)
that the real iOS 9 system library exports but the stub leaves out.
"""
import pathlib, re, sys

sdk = pathlib.Path(sys.argv[1])
ARCHS = "[ armv7, armv7s, arm64 ]"
BASICS = ("_memchr _memcmp _memcpy _memmove _memset _memccpy _memset_pattern4 _memset_pattern8 _memset_pattern16 "
          "_strchr _strcmp _strncmp _bzero").split()

for f in sdk.rglob("*.tbd"):
    if f.is_symlink():
        continue
    s = old = f.read_text(errors="surrogateescape")
    for a, b in ((", i386, x86_64 ]", " ]"), ("[ i386, x86_64 ]", "[ armv7s ]"), (", x86_64 ]", " ]"), (", i386 ]", " ]")):
        s = s.replace(a, b)
    if re.search(r"^install-name:\s+/usr/lib/libSystem\.B\.dylib", s, re.M):
        s = s.replace("exports:\n", f"exports:\n  - archs:              {ARCHS}\n    symbols:            [ {', '.join(BASICS)} ]\n", 1)
    if s != old:
        f.write_text(s, errors="surrogateescape")

for name in sorted(set(re.findall(r"/usr/lib/system/lib[\w.]+\.dylib", (sdk / "usr/lib/libSystem.B.tbd").read_text()))):
    stub = sdk / (name[1:-len(".dylib")] + ".tbd")
    if not stub.exists():
        print("adding", stub.name)
        stub.write_text(f"---\narchs:                 {ARCHS}\nplatform:              ios\ninstall-name:          {name}\n"
                        f"current-version:       1\ncompatibility-version: 1\nexports:\n  - archs:              {ARCHS}\n"
                        f"    symbols:            [ _mr_unused_stub ]\n...\n")
