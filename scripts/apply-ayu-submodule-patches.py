"""Apply AyuGram changes on top of upstream submodule checkouts.

AyuGram's `lib_tl`, `codegen` and `lib_ui` forks carry a handful of commits
that the upstream `desktop-app` repositories don't have. Those forks cannot
be moved to the newer upstream commits without push access, so this
repository pins the upstream commits and keeps the AyuGram changes as patch
files in `scripts/ayu-submodule-patches/`.

Every `<name>.patch` file in that directory is applied to the submodule at
`Telegram/<name>`, so adding a patch file is enough to wire up a new
submodule.

Run this after `git submodule update --init --recursive` and before
configure/build:

    python scripts/apply-ayu-submodule-patches.py

The script is idempotent: if a patch is already applied it is skipped.
"""

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
PATCHES_DIR = os.path.join(ROOT, "scripts", "ayu-submodule-patches")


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


def discover_patches():
    patches = []
    if not os.path.isdir(PATCHES_DIR):
        return patches
    for name in sorted(os.listdir(PATCHES_DIR)):
        if not name.endswith(".patch"):
            continue
        submodule = "Telegram/" + name[:-len(".patch")]
        patches.append((submodule, os.path.join(PATCHES_DIR, name)))
    return patches


def main():
    patches = discover_patches()
    if not patches:
        print("[skip] no patches found in {}".format(PATCHES_DIR))
        return 1

    failed = False
    for submodule, patch in patches:
        directory = os.path.join(ROOT, submodule)
        if not os.path.isdir(directory):
            print("[skip] {} is not checked out".format(submodule))
            failed = True
            continue

        applied = git(
            directory, "apply", "--reverse", "--check", patch
        )
        if applied.returncode == 0:
            print("[ok] {}: AyuGram patch already applied".format(submodule))
            continue

        print("[..] {}: applying {}".format(
            submodule, os.path.basename(patch)))
        result = git(directory, "apply", "--3way", patch)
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
