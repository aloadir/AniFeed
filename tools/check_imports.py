#!/usr/bin/env python3
"""Checks that iOS 9.3 has everything the app asks for, in the library where the app looks for it.

An app built with a newer SDK can compile well and still close as soon as it opens, because it looks
for something that iOS 9 keeps in another library. Needs:  pip install lief
Usage: tools/check_imports.py <app executable> <iPhoneOS9.3.sdk>
"""
import pathlib, re, sys
import lief

app, sdk = sys.argv[1], pathlib.Path(sys.argv[2])
lists = {}
# iOS 9 has these basic functions, but the SDK's list leaves them out.
BASICS = set("_memchr _memcmp _memcpy _memmove _memset _memccpy _memset_pattern4 _memset_pattern8 _memset_pattern16 "
             "_strchr _strcmp _strncmp _bzero".split())

def exports(library):
    """Names listed for a library, including those of the libraries it passes on."""
    if library in lists:
        return lists[library]
    lists[library] = names = set()
    path = sdk / library.lstrip("/")
    stub = path.with_suffix(".tbd") if path.suffix == ".dylib" else path.with_name(path.name + ".tbd")
    if not stub.exists():
        return names
    text = stub.read_text(errors="replace")
    for kind, body in re.findall(r"^\s*(symbols|weak-def-symbols|objc-classes|objc-ivars|re-exports|thread-local-symbols):\s*\[(.*?)\]", text, re.S | re.M):
        items = [x.strip().strip("'\"") for x in body.split(",")]
        if kind == "objc-classes":
            for x in items:
                names |= {"_OBJC_CLASS_$" + x, "_OBJC_METACLASS_$" + x, "_OBJC_EHTYPE_$" + x}
        elif kind == "objc-ivars":
            names |= {"_OBJC_IVAR_$" + x for x in items}
        elif kind == "re-exports":
            for x in items:
                names |= exports(x)
        else:
            names |= set(items)
    return names

binary = lief.MachO.parse(app).at(0)
total, missing = 0, []
for s in binary.imported_symbols:
    if not (s.has_binding_info and s.binding_info.has_library):
        continue
    total += 1
    library = s.binding_info.library.name
    if s.name not in exports(library) and s.name not in BASICS:
        missing.append((s.name, library, s.binding_info.weak_import))
for name, library, weak in sorted(missing):
    print(("optional " if weak else "MISSING  ") + name, "in", library)
bad = [m for m in missing if not m[2]]
print(f"{total} imports checked, {len(bad)} missing")
sys.exit(bool(bad))
