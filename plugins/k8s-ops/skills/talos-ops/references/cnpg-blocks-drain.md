# A single-instance CNPG cluster blocks a drain

`talosctl upgrade` drains by default, and a **1-instance CNPG cluster can never be
drained**: CNPG creates a `postgres-primary` PDB with `minAvailable: 1`, so the sole
primary reports 0 allowed disruptions and eviction blocks until `--drain-timeout`
expires. Find them at drain time rather than from a list —
`kubectl get clusters.postgresql.cnpg.io -A -o jsonpath='{range .items[?(@.spec.instances==1)]}…'`
— because the set changes (a deleted one reschedules onto a not-yet-drained node, so it
moves once per remaining node in a rolling reboot).

**Instance count is the wrong test — "no ready peer on another node" is the right one.** A
2-instance cluster with both instances on the drained node blocks exactly like a 1-instance one:
the drain evicts the replica first, the replica has nowhere to land (the nodes are near full on memory
requests), and the primary then has no ready peer to switch over to, so its PDB holds for the
full timeout. Select primaries on the node with no Ready instance of their cluster elsewhere, and
delete them **after** the cordon — deleted before it, the pod can reschedule straight back onto the
same node.

**Why:** the failure is silent and expensive — the drain burns its whole timeout, the
upgrade never runs, and the node is left **cordoned**. That cordon then cascades: its
Rook OSD goes Pending (OSDs are node-pinned), and any RBD volume still mapped on the
node keeps its exclusive lock, stranding pods elsewhere in `ContainerCreating` with
Multi-Attach errors.

**How to apply:** before draining a node, delete any single-instance CNPG primary pod
sitting on it — deletion bypasses the PDB and CNPG rebuilds it on another node reusing
the same RBD PVC. Gate each node on *all pods Running*, not just `ceph pg stat` clean;
the PG check passes while pods are stranded. If an upgrade does abort, **uncordon the
node first** — that alone recovers the OSD and lets the leaked RBD map release. Never
force-delete a `VolumeAttachment` to clear a Multi-Attach error without checking
`rbd status <pool>/<image>` first: a live watcher/exclusive lock means the image is
still mapped and deleting the attachment risks corruption.

- CNPG's own knob for the same job is `spec.enablePDB: false` for the maintenance window and back to
  `true` after (`nodeMaintenanceWindow` now warns in favour of it).
- For multi-instance clusters, `kubectl cnpg promote` a replica off the node first. It is not needed for
  the drain, but it turns an unplanned failover into a clean switchover. A promote aimed at a replica whose
  own node rebooted a minute earlier can be silently dropped (target reverts, no error): wait for
  `currentPrimary` to change and retry once. A switchover that never reaches "healthy" is worth reading:
  one sat at "Switchover in progress" because the demoted primary must archive its WAL first and that
  cluster's archiving had been failing for days.
  The operator also switches over by itself once the primary's node is cordoned (reason "primary
  instance was running on unschedulable node"), so a scripted promote right after the cordon can
  report "already the primary". Harmless.

**Never put a "PGs active+clean" gate between drain and uncordon.** The drained node's own
OSD cannot run while it is cordoned, so the gate can never pass — it holds the cordon, and
on size-1 pools that is a data outage (`stale` PGs, blocked client I/O) for the gate's whole
timeout. Measured: 22 minutes, from re-running a gated script against a node an earlier
failed attempt had left drained. Gate only before the cordon and after the uncordon, and
keep drain → reboot → uncordon back-to-back.
