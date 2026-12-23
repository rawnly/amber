---
packages:
  lua:amber:
    type: patch
---

## Add `--json` to `amber outdated`

`amber outdated --json` prints each plugin's current and target commit, target ref, whether it is outdated, the incoming commits, and any error, for scripts.
