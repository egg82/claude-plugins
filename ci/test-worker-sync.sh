#!/usr/bin/env bash
# adapters/worker.md is the OpenCode/pi copy of plugins/delegation/agents/worker.md, rewritten where the
# harnesses differ (no Claude tool names; nothing resumes a child after a background run). It cannot be
# generated, so this pins the Claude file it was last reconciled with: a change there fails here until
# someone carries it into adapters/worker.md and updates SYNCED below.
set -uo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SYNCED=e0b74e29258b7c45
now=$(sha256sum "$ROOT/plugins/delegation/agents/worker.md" | cut -c1-16)
[ -s "$ROOT/adapters/worker.md" ] || { echo "FAIL adapters/worker.md is missing or empty"; exit 1; }
if [ "$now" != "$SYNCED" ]; then
  echo "FAIL plugins/delegation/agents/worker.md changed ($SYNCED -> $now): carry the change into adapters/worker.md, then set SYNCED=$now in ci/test-worker-sync.sh"
  exit 1
fi
echo "pass=1 fail=0 (adapters/worker.md reconciled with agents/worker.md $SYNCED)"
