"""Apply AyuGram changes on top of upstream submodule checkouts.

AyuGram's `codegen` and `lib_ui` forks carry a handful of commits that the
upstream `desktop-app` repositories don't have. Those forks cannot be moved
to the newer upstream commits without push access, so this repository pins
the upstream commits and keeps the AyuGram changes as patch files in
`scripts/ayu-submodule-patches/`.

Run this after `git submodule update --init --recursive` and before
configure/build:

    python scripts/apply-ayu-submodule-patches.py

The script is idempotent: if a patch is already applied it is skipped.
"""

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))

PATCHES = [
    ("Telegram/codegen", "scripts/ayu-submodule-patches/codegen.patch"),
    ("Telegram/lib_ui", "scripts/ayu-submodule-patches/lib_ui.patch"),
]


def git(directory, *args, check=False):
    result = subprocess.run(
        ["git", "-C", directory, *args],
        capture_output=True,
        text=True,
    )
    if check and result.returncode != 0:
        raise RuntimeError(
            "git -C {} {} failed:\n{}{}".format(
                directory, " ".join(args), result.stdout, result.stderr
            )
        )
    return result


def main():
    failed = False
    for submodule, patch in PATCHES:
        directory = os.path.join(ROOT, submodule)
        patch_path = os.path.join(ROOT, patch)
        if not os.path.isdir(directory):
            print("[skip] {} is not checked out".format(submodule))
            failed = True
            continue
        if not os.path.isfile(patch_path):
            print("[skip] patch not found: {}".format(patch_path))
            failed = True
            continue

        applied = git(
            directory, "apply", "--reverse", "--check", patch_path
        )
        if applied.returncode == 0:
            print("[ok] {}: AyuGram patch already applied".format(submodule))
            continue

        print("[..] {}: applying {}".format(submodule, patch))
        result = git(directory, "apply", "--3way", patch_path)
        if result.returncode != 0:
            print(result.stdout)
            print(result.stderr)
            print("[fail] {}: patch does not apply".format(submodule))
            failed = True
        else:
            print("[ok] {}: patch applied".format(submodule))

    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
