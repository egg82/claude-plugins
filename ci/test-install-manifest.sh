#!/usr/bin/env bash
# adapters/install.json is read by installers outside this repo. One may refuse an entry that is not
# a bare filename, and OpenCode would load a .js/.ts support file as an OpenCode plugin. Check the manifest keeps
# those promises and names only files that exist, so a rename here fails CI rather than an install.
set -uo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
python3 - "$ROOT/adapters" <<'PY'
import json, os, sys
d = sys.argv[1]
m = json.load(open(os.path.join(d, "install.json")))
bad = []
if m.get("schema") != 1:
    bad.append(f"schema is {m.get('schema')!r}, expected 1")
extra = set(m) - {"schema", "pi", "opencode", "support"}
if extra:
    bad.append(f"unknown keys {sorted(extra)}")
n = 0
for key, exts in (("pi", (".ts",)), ("opencode", (".js", ".ts")), ("support", None)):
    for f in m.get(key, []):
        n += 1
        if "/" in f or f in (".", "..") or not f:
            bad.append(f"{key}: {f!r} is not a bare filename")
        elif not os.path.isfile(os.path.join(d, f)):
            bad.append(f"{key}: adapters/{f} does not exist")
        if exts and not f.endswith(exts):
            bad.append(f"{key}: {f} should end in {'/'.join(exts)}")
        if exts is None and f.endswith((".js", ".ts", ".mjs", ".cjs")):
            bad.append(f"support: {f} would load as an OpenCode plugin")
if n == 0:
    bad.append("manifest lists no files")
for b in bad:
    print("FAIL", b)
print(f"pass={0 if bad else 1} fail={len(bad)} ({n} entries)")
sys.exit(1 if bad else 0)
PY
