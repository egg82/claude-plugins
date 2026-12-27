# Sourced by the prefix bash-footgun-gate.sh puts on a command, never by hand. Each guard stays out of
# the way until the thing it guards against really happens, so the command does not have to be resent:
#   cd fails, then a git write        -> the git write is refused (it would hit the wrong checkout)
#   git commit fails, then git push   -> the push is refused (it would ship older commits)

# An alias of the same name would break the definitions below, and so drop the guard without a word.
unalias cd git 2>/dev/null

_sg_mark="${XDG_RUNTIME_DIR:-/tmp}/claude-commit-failed.$$"   # a file: `git commit | tail` runs in a subshell
rm -f "$_sg_mark"   # one left by an earlier process with this pid

cd() {
  local a to=
  for a in "$@"; do to=$a; done
  if ! builtin cd "$@"; then _sg_cd=${to:-\~}; return 1; fi
  # After a failed cd, a relative one lands somewhere under the wrong directory: only an absolute one clears it.
  case $to in ''|/*) _sg_cd= ;; esac
}

git() {
  local a skip= sub= elsewhere= rc
  for a in "$@"; do
    if [ -n "$skip" ]; then
      [ "$skip" = C ] && case $a in /*) elsewhere=1 ;; esac
      skip=; continue
    fi
    case $a in
      -C) skip=C ;;
      -c) skip=c ;;
      --git-dir=/*) elsewhere=1 ;;
      -*) ;;
      *) sub=$a; break ;;
    esac
  done
  case $sub in
    rebase|push|commit|reset|checkout|switch|merge|clean|stash|worktree)
      if [ -n "${_sg_cd:-}" ] && [ -z "$elsewhere" ]; then
        echo "shell-guards: 'cd $_sg_cd' failed, so 'git $sub' was NOT run (it would have run in $PWD)" >&2
        return 1
      fi ;;
  esac
  # The mark stays until a commit succeeds, so a retry (`git push || git push -u ...`) is refused too.
  if [ "$sub" = push ] && [ -e "$_sg_mark" ]; then
    echo "shell-guards: the 'git commit' before it failed, so 'git push' was NOT run. If that is fine (nothing to commit), push in a command of its own." >&2
    return 1
  fi
  command git "$@"; rc=$?
  if [ "$sub" = commit ]; then
    if [ "$rc" -eq 0 ]; then rm -f "$_sg_mark"; else : > "$_sg_mark"; fi
  fi
  return "$rc"
}
