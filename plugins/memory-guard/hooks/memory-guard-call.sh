# hook-version: 3   # bump on any behaviour change
# Sourced (never executed) before every Bash tool command, through the CLAUDE_ENV_FILE that
# memory-guard-sessionstart.sh writes. It moves the shell that is about to run the command into its own
# transient systemd scope, capped at MEMORY_GUARD_CALL_MAX bytes with no swap, inside the slice that
# caps all of Claude's tool calls together. A runaway command is then OOM-killed inside its own scope:
# the command fails with exit 137, and the session, the other sessions and the desktop keep running.
#
# Claude Code runs this file in the same shell process as the command, so moving `$$` moves the
# command too, and `cd` keeps carrying over between calls. The command text is never rewritten, which
# keeps permission rules and other hooks matching exactly what Claude sent.
#
# It also gives the command an empty input. Claude Code adds `< /dev/null` itself, except when the command
# already contains a redirect or heredoc; then the shell keeps an open socket as its input, and the first
# program that reads it (a bare `cat`, `ssh`, `python -`) waits for ever. In the background nothing ends
# that, and the subagent or session waiting on it hangs too. A command's own `<` and pipes still win.
#
# Runs in bash or zsh. Prints nothing. When anything fails, the command runs uncapped, as it would
# without this plugin.
if [ -n "${MEMORY_GUARD_CALL_MAX:-}" ] && [ -r "/proc/$$/cgroup" ] && command -v busctl >/dev/null 2>&1; then
  case "$(< "/proc/$$/cgroup")" in
    */claude-call-*.scope) ;;   # already moved (the env file was sourced twice)
    *)
      _mg_unit="claude-call-$$-${RANDOM}.scope"
      if busctl --user --timeout=2 call org.freedesktop.systemd1 /org/freedesktop/systemd1 \
          org.freedesktop.systemd1.Manager StartTransientUnit 'ssa(sv)a(sa(sv))' "$_mg_unit" fail 6 \
          PIDs au 1 "$$" Slice s "${MEMORY_GUARD_SLICE:-claude-tools.slice}" \
          MemoryMax t "$MEMORY_GUARD_CALL_MAX" MemorySwapMax t 0 \
          OOMPolicy s continue CollectMode s inactive-or-failed 0 >/dev/null 2>&1; then
        # StartTransientUnit returns before systemd has moved the process, so without this wait some
        # commands run in the old cgroup. Wait up to half a second for the move to land.
        for _mg_i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 \
                     26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50; do
          case "$(< "/proc/$$/cgroup")" in */"$_mg_unit") break ;; esac
          sleep 0.01
        done
      fi
      unset _mg_unit _mg_i
      ;;
  esac
fi
if [ -S /dev/fd/0 ]; then exec < /dev/null; fi
