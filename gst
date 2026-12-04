#!/usr/bin/env python3

import argparse
import os
import subprocess
import sys
import unicodedata


STATUS_COLORS = {"clean": 32, "dirty": 33, "push!": "38;5;178", "error": 31}
COUNT_COLORS = {"CHANGED": 33, "ADDED": 32, "REMOVED": 31}
HEADINGS = ("REPOSITORY", "STATUS", "BRANCH", "CHANGED", "ADDED", "REMOVED", "DETAILS")


def visible(text):
    return text if text.isprintable() else repr(text)


def git(repo, *args, input=None):
    return subprocess.run(
        ["git", "--no-optional-locks", "-C", repo, "--git-dir=.git", *args],
        capture_output=True,
        check=True,
        input=input,
    ).stdout


def line_counts(repo, initial):
    base = "HEAD"
    if initial:
        base = git(repo, "hash-object", "-t", "tree", "--stdin", input=b"").strip().decode("ascii")
    diff = git(
        repo,
        "diff",
        "--numstat",
        "--no-color",
        "--no-ext-diff",
        "--no-textconv",
        "--find-renames",
        "--ignore-submodules=all",
        base,
        "--",
    )
    added = removed = 0
    for line in diff.splitlines():
        insertions, deletions, _ = line.split(b"\t", 2)
        if insertions != b"-":
            added += int(insertions)
            removed += int(deletions)
    return str(added + removed), str(added), str(removed)


def status(repo):
    output = git(
        repo,
        "status",
        "--porcelain=v2",
        "-z",
        "--branch",
        "--ahead-behind",
        "--no-renames",
        "--untracked-files=normal",
        "--ignore-submodules=none",
    )
    headers = {}
    changes = set()
    for record in output.split(b"\0"):
        if record.startswith(b"# "):
            key, _, value = record[2:].partition(b" ")
            headers[key] = value
        elif record:
            changes.add(record[:1])

    commit = headers[b"branch.oid"].decode("ascii")
    initial = commit == "(initial)"
    details = []
    if b"u" in changes:
        details.append("conflicted")
    if initial:
        details.append("no commits")
    ahead = 0
    if b"branch.ab" in headers:
        ahead, behind = map(int, headers[b"branch.ab"].split())
        if ahead:
            details.append(f"ahead {ahead}")
        if behind:
            details.append(f"behind {-behind}")

    branch = visible(os.fsdecode(headers[b"branch.head"]))
    counts = line_counts(repo, initial) if changes - {b"?"} else ("0", "0", "0")
    if changes:
        state = "dirty"
    elif ahead > 0:
        state = "push!"
    elif (
        b"branch.ab" not in headers
        and not initial
        and branch != "(detached)"
        and git(repo, "remote")
        and not git(repo, "for-each-ref", "--contains", commit, "--count=1", "--format=%(refname)", "refs/remotes")
    ):
        state = "push!"
        details.append("upstream missing" if b"branch.upstream" in headers else "no upstream")
    else:
        state = "clean"
    return (state, branch, *counts, ", ".join(details))


def cell_width(text):
    return sum(
        2 if unicodedata.east_asian_width(char) in ("W", "F") else 1
        for char in text
        if unicodedata.category(char) not in ("Mn", "Me")
    )


def colorize(text, code):
    return f"\033[{code}m{text}\033[0m" if code is not None else text


def print_table(rows, color):
    if not rows:
        return
    widths = [max(map(cell_width, column)) for column in zip(HEADINGS[:-1], *rows)]
    divider = tuple("─" * width for width in (*widths, len(HEADINGS[-1])))
    for row in (HEADINGS, divider, *rows):
        cells = []
        for index, (cell, width) in enumerate(zip(row, widths)):
            padding = " " * (width - cell_width(cell))
            if color:
                heading = HEADINGS[index]
                if heading == "STATUS":
                    cell = colorize(cell, STATUS_COLORS.get(cell))
                elif heading in COUNT_COLORS and cell.isdecimal() and cell != "0":
                    cell = colorize(cell, COUNT_COLORS[heading])
            cells.append(padding + cell if index >= 3 else cell + padding)
        print("  ".join((*cells, row[-1])).rstrip())


def main():
    argparse.ArgumentParser(
        description="Show Git status for this directory and its immediate subdirectories."
    ).parse_args()
    color = sys.stdout.isatty() and os.environ.get("TERM") != "dumb" and not os.environ.get("NO_COLOR")
    exit_code = 0
    rows = []
    try:
        for repo in [".", *sorted(os.listdir())]:
            if not os.path.isdir(repo) or not os.path.exists(os.path.join(repo, ".git")):
                continue
            try:
                cells = status(repo)
            except subprocess.CalledProcessError as error:
                message = os.fsdecode(error.stderr).splitlines()
                details = visible(message[0]) if message else "Git command failed"
                cells = ("error", "", "", "", "", details)
                exit_code = 1
            rows.append((visible(repo), *cells))
    except OSError as error:
        print(f"gst: {error}", file=sys.stderr)
        return 1
    print_table(rows, color)
    return exit_code


if __name__ == "__main__":
    sys.exit(main())
