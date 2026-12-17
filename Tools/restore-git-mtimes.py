#!/usr/bin/env python3
"""Sets each tracked file's mtime and atime to the committer time of the last commit that changed it.

A fresh checkout stamps every file with the checkout time, so Xcode's incremental build treats
every file as modified even when a restored DerivedData cache matches the sources. With mtimes
taken from history, unchanged files keep the same mtime from run to run.

A merge commit counts as changing the files that differ from its first parent. CI checks out a
pull request's merge commit, so a file that both the pull request and main changed gets the merge
commit's time rather than main's, and is never mistaken for main's version in a cache built there.

Reads history in one `git log` pass, which needs commits and trees but no blobs, so it works in a
`blob:none` partial clone. Changes only mtimes and atimes: never file contents or Git state.
Symlinks get their own times; their targets are left alone. Run from anywhere in the work tree.
"""

import os
import subprocess
import sys
import time


def git(*args, cwd=None):
    return subprocess.run(["git", *args], cwd=cwd, check=True, stdout=subprocess.PIPE).stdout


def last_change_times(root, tracked):
    """Maps each tracked path (bytes) to the committer time of the newest commit that changed it."""
    # Each commit prints "\0<time>\0" and then "\n" and its paths, each ending in "\0". A path is
    # never empty, so an empty field marks the next commit's time.
    log = git(
        "log", "--format=%x00%ct", "--name-only", "--no-renames", "--diff-merges=first-parent", "-z",
        cwd=root,
    )
    times = {}
    fields = log.split(b"\0")
    commit_time = None
    first_path = False
    index = 0
    while index < len(fields):
        field = fields[index]
        index += 1
        if not field:
            if index < len(fields) and fields[index]:
                commit_time = int(fields[index])
                first_path = True
                index += 1
            continue
        if first_path:
            field = field.removeprefix(b"\n")
            first_path = False
        if field in tracked and field not in times:
            times[field] = commit_time
    return times


def main():
    start = time.monotonic()
    root = git("rev-parse", "--show-toplevel").strip()
    if git("rev-parse", "--is-shallow-repository", cwd=root).strip() == b"true":
        print(
            "error: shallow clone: most files would get the oldest fetched commit's time. "
            "Fetch full history, such as actions/checkout's fetch-depth: 0.",
            file=sys.stderr,
        )
        return 1
    tracked = set(path for path in git("ls-files", "-z", cwd=root).split(b"\0") if path)
    times = last_change_times(root, tracked)
    for path, commit_time in times.items():
        try:
            os.utime(os.path.join(root, path), (commit_time, commit_time), follow_symlinks=False)
        except FileNotFoundError:
            pass  # Tracked but deleted from the work tree.
    print(
        f"Set mtimes of {len(times)} of {len(tracked)} tracked files from Git history "
        f"in {time.monotonic() - start:.1f} s."
    )


if __name__ == "__main__":
    sys.exit(main())
