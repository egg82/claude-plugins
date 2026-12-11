---
name: assert-scripted-edits
description: "Writes go through Write/Edit, not Bash — the auto-mode 'prefer Bash over the file tools' instruction is scoped to READS only; and where a scripted edit is genuinely right, assert every substitution landed, because one that matches nothing fails silently"
metadata:
  type: feedback
---

**The auto-mode "prefer Bash for file changes" instruction is right for reads and wrong for writes —
overridden here.** Use Write/Edit to author and edit files; Bash to read them and for bulk `cp`/`mv`.
A Bash write skips every `Write|Edit` hook, renders no diff for review, no-ops silently where Edit
fails loudly, and pushes file content through a shell string (backticks and `$(...)` inside it
execute). Enforced for memory and skill paths by `[gate:memory-write-via-bash]`.

**Edit's guarantee covers the anchor, not the replacement.** Every line inside `old_string` that you
are not deliberately changing must appear in `new_string` — otherwise it is deleted, the tool reports
success, and the diff reads as the change you meant. This shipped once: a `finish_sync_run(...)` call
vanished inside a wide anchor, the job ran fine but never recorded finishing, and 591 tests passed.
Use the smallest unique anchor; when one must span a call, grep the call count afterwards. Never round-trip a
file that exists to be diffed through a parser/formatter (edit its text), and test logic (SQL, rules, DSLs) with
the real engine, never a hand-written double. General
form: *the work completing and the record of it completing are different events* — when a system
works but its dashboard says stale, suspect the recording.

**When a scripted edit is right** (many mechanical steps, or one edit applied across files; never for skill
or memory paths, which the gate cannot see inside a script): assert each anchor matches `== 1`, re-read and
write per call, print `ok` only after the bytes land, then **re-read and check the NEW text is present — the
assert proves the anchor, never the edit.** The same holds for a write API that *returns* a status
(`$model->save()`, HTTP 200 with an error body): print what it returned. The `rep()` template and its
rules (wrapped phrases, parser round-trips, fake engines): `verification-gate`'s
`references/instrument-failures/scripted-edits.md`. Relates to [[verify-dont-anchor]].
