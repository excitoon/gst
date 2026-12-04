# `gst`

Show the status of Git worktrees in the current directory and its immediate subdirectories.

```text
$ gst
REPOSITORY  STATUS  BRANCH      CHANGED  ADDED  REMOVED  DETAILS
──────────  ──────  ──────────  ───────  ─────  ───────  ───────
buildpot    clean   main              0      0        0
reasm       push!   master            0      0        0  ahead 1
test_rules  dirty   (detached)        8      6        2
```

Green means clean, yellow means dirty, and red means Git could not read the status. Staged, unstaged, untracked, and conflicted changes all count as dirty. A clean branch shows muted golden-yellow `push!` if it is ahead of its upstream, or if it has no usable upstream, has a configured remote, and its tip is absent from all local remote-tracking refs. Set `NO_COLOR=1` to disable color in a terminal.

Line counts cover the combined staged and unstaged diff for tracked text files against `HEAD`, or against an empty tree before the first commit. `CHANGED` is the sum of `ADDED` and `REMOVED`. Positive counts are yellow for `CHANGED`, green for `ADDED`, and red for `REMOVED`.

Requires Git and Python 3.7 or later. Run `./gst` directly from the checkout, or install the command with `pip install .` and run `gst` from the directory you want to scan.
