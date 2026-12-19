#!/usr/bin/env python3
"""setup-ai.json tells an installer which packs (`default_packs`, plugins/<name>) and stances
(`default_stances`, stances/always-on/<name>.md) to preselect for OpenCode and pi. A malformed file
reaches every installer on its next update, so check its shape and that every default names something
that exists here. `models` is refused: which models a machine can call depends on its provider and key,
so that list belongs in the installer's own config. Run: python3 ci/test-setup-ai-json.py [path]"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def names_problems(key, names, exists):
    if not isinstance(names, list) or not names:
        return [f"{key} must be a non-empty list"]
    out = []
    for n in names:
        if not isinstance(n, str) or not exists(n):
            out.append(f"{key}: {n!r} does not exist in this marketplace")
    if len(set(map(str, names))) != len(names):
        out.append(f"{key}: duplicate entries")
    return out


def problems(data, root=ROOT):
    if not isinstance(data, dict):
        return ["top level must be an object"]
    unknown = sorted(set(data) - {"default_packs", "default_stances"})
    return (
        [f"unexpected keys {unknown}"] * bool(unknown)
        + names_problems("default_packs", data.get("default_packs"),
                         lambda n: "/" not in n and (root / "plugins" / n).is_dir())
        + names_problems("default_stances", data.get("default_stances"),
                         lambda n: "/" not in n and (root / "stances" / "always-on" / f"{n}.md").is_file())
    )


def selftest():
    base = {"default_packs": ["writing"], "default_stances": ["prefer-subtraction"]}
    cases = [
        (base, 0),
        ({**base, "models": [{"model": "p/m", "name": "N", "use": "U"}]}, 1),
        ({"default_packs": ["writing"]}, 1),
        ({**base, "default_packs": ["no-such-pack"]}, 1),
        ({**base, "default_packs": ["../plugins"]}, 1),
        ({**base, "default_packs": []}, 1),
        ({**base, "default_stances": ["no-such-stance"]}, 1),
        ({**base, "default_stances": ["writing", "writing"]}, 3),
    ]
    bad = [(d, n, problems(d)) for d, n in cases if len(problems(d)) != n]
    for d, n, got in bad:
        print(f"selftest FAIL: {d} -> {got}, expected {n} problem(s)")
    return not bad, len(cases)


def main():
    ok, n = selftest()
    if not ok:
        return 1
    path = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "setup-ai.json"
    try:
        data = json.loads(path.read_text())
    except (OSError, ValueError) as e:
        print(f"FAIL {path}: {e}")
        return 1
    found = problems(data)
    for p in found:
        print(f"FAIL {p}")
    if found:
        return 1
    print(f"pass: {len(data['default_packs'])} packs, "
          f"{len(data['default_stances'])} stances; selftest {n} cases")
    return 0


if __name__ == "__main__":
    sys.exit(main())
