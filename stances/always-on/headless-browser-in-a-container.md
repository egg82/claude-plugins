---
name: headless-browser-in-a-container
description: Render HTML and LOOK at it before calling it done — and if this host has no browser, a headless one is a container run away — load the headless-render skill before calling any HTML work done
metadata:
  type: feedback
---

Render HTML a human will see and look at it before calling it done; no browser on `PATH` is not a stop
(podman gives one). The frontend plugin's `html-render-gate.sh` enforces this at Stop; method in the
`headless-render` skill.

**Before any visual claim from an automated live browser, assert `document.visibilityState ===
"visible"`.** A backgrounded tab stops `requestAnimationFrame`, so canvas/WebGL/maps/charts silently
stop drawing while screenshots still return — this produced a published false defect report once.
Prefer a container render for anything about rendering; keep the live browser for interaction,
console and network.
