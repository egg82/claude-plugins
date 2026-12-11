---
name: print-names-not-values
description: When inspecting config, env or secrets, print field NAMES plus a hash or length — never values; redact by allow-list because a deny-list of secret-ish substrings always misses one
metadata:
  type: feedback
---

When dumping config, env or secret material, print **names plus `<set>`/`<empty>`/`sha256[:12]`/length,
never values**; name in advance any single field you genuinely must see. A transcript cannot be
un-published, and one leaked OIDC secret cost a rotation across several secret-store paths, derived
Secrets in more than one namespace, restarts and a monitoring rule — count that chain before printing.

- **Allow-list, never deny-list.** A guard of `'pass' in f or 'user' in f` missed `client_secret`;
  the set of words meaning "secret" is open. Print fields you decided are safe; reduce the rest.
  Hashes answer the real questions (set? changed? same in two places?) better than seeing the value.
- **A hash hides only high-entropy values** (a hashed list of people's names fell to a dictionary): never ship
  names, hosts or IPs in hashed form; keep them out of the tree (a CI secret). A hash also **cannot tell you the
  probe failed** (`len=20` was `(Property not found)`): test the raw value against the not-found shape first.
- **A `ps` listing is a credential surface** — `podman exec` / `distrobox enter` put the whole
  environment in argv. It has leaked a key here twice.
- **Diffing near-duplicate configs prints exactly the secret**: mask values on both sides, never a length filter.
- The secret-guard plugin's secret-redact hook is a backstop, not proof of clean output, and it redacts your own
  probe's errors too: fetch a secret in a separate command from the probe that uses it.

Those traps in full (mask command, error vocabulary, `mask-values.py`): `shell-footguns`'s
`references/processes-remote-containers.md` § Secrets.

**If a value does escape, say so first, before anything else in the message** — rotation is cheap and
only starts once someone knows. Rotate by adding the new credential, verifying it, then deleting the old.

Relates to [[verify-dont-anchor]], [[preserve-before-destroying]].
