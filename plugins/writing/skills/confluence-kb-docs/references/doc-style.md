# Doc style traps

The audience thesis is in `SKILL.md`; these are the traps it does not cover. The first is a safety trap in
any doc with shell snippets.

## Placeholders in shell blocks

**Never put `<angle-bracket>` placeholders in a shell code block.** `<` and `>` are redirection operators anywhere in a word,
so a pasted `rm -rf /home/<user>/.thing` does not fail cleanly telling the reader to substitute. Verified three ways: with no file
named `user` in the cwd the command never runs (`bash: user: No such file or directory`); with one present it parses to
`rm -rf /home/` plus redirects; and a flag form (`cmd -u <user> -f PATTERN`) exits 0 having swallowed `-f PATTERN` into
a file named `-f` and run with the wrong argv. A doc that ships this has shipped a delete-every-home-directory command. Instead,
assign a real example value to a variable on its own line (`TARGET_USER=jdoe   # EDIT this line`), reference `"$TARGET_USER"`
afterwards, and add a guard that fails loudly (`[ -d "/home/$TARGET_USER" ] || echo STOP`); better, derive the value so nothing
needs substituting (`$(id -u)`, `"$(basename "$PWD")"`). An `# EDIT` line gets pasted unedited, so it is the last resort and only with the guard.
If the reader must supply a value, prompt for it inside one logical line (`read -rp "Name: " N && ... \`): a separate `read` line takes the next
pasted line as its answer. Angle brackets are fine in prose and inside single quotes (an `awk` program), never bare in a pasted command.

## Code blocks are pasted whole

Readers paste whole blocks, unread, in page order, so each block must be safe and correct that way.

- **One action per block.** A destructive or state-changing line (`rm`, `remove`, a rollback) never shares a block with read-only ones;
  give it its own block behind a warning macro.
- **No prompts.** A pasted `[y/N]` either waits or eats the next pasted line; pass `-y`/`--yes`.
- **Never cross into another shell mid-block.** After `ssh`, `su` or a container `enter`, the remaining lines run on the host when that
  shell exits, and even a one-shot `ssh host cmd` reads the rest of the paste as its input. Use the one-shot form, at most one such line
  per block and last, chaining inside it with `sh -c '... && ...'`.
- **No `cd ~/your-project`.** It fails and the next line acts on the home folder; say "in your project folder" in prose.
- **Alternatives are not a block.** Two "pick one" `create` lines make both; show one and put the other in prose.
- **The first example's name ends up on every machine.** Use a neutral name for the generic example.
- Test it the way it is used: replay each rendered block, in order, on stdin to a shell on a test machine, then check from a fresh login shell.

## Troubleshooting page shape

Open with the symptom, bolded, ideally the exact error text a reader would search for. Offer an anchor jump to the fix at once, and
reassure on data safety in the same breath if true. Fix first, theory last: put the explanation in a "Why this happens" section at the
bottom labelled "you don't need any of this to apply the fix above". Close with a one-line summary, a "Confirm it worked" check and a short
list of near-miss error variants.

## Anti-patterns caught in review

- **Conversational leakage**: reassurances and asides that defend a design decision answer an objection the reader never raised.
- **Parenthetical asides that editorialize** explain the system's reasoning, not the reader's task.
- **A decision table whose heading contradicts its rows** ("reach for the escape hatch when" over rows of easy built-in tools).
- **One example name reused everywhere** (`dev` for every container) teaches a bad habit; name examples for their purpose.
- **Burying the must-read**: a rule that prevents a common mistake goes before the commands; people copy-paste and skip prose.
- **Don't document mechanism the user never touches**: show the command as typed, not the wrapper under it.
- Section numbers that drift when sections are reordered ("see section N").
