"""Relax the exact serde pin in wallet-engine's manifest.

wallet-engine pins serde to an exact crates.io version, for example

    serde = { version = "=1.0.229", features = ["derive"] }

Cargo refuses to resolve a pinned version once crates.io yanks it (serde
1.0.229 was yanked when 1.0.230 shipped), so `tdesktop_rust` cannot be built
until the pin is relaxed. The workspace members already use caret
requirements, so only the exact `=` match in the root manifest is changed:
`=1.0.229` becomes `1.0.229`, which still requires at least the version the
authors pinned and lets Cargo choose the newest non-yanked 1.0.x release.

The upstream patch is applied before this script runs, so the manifest is
modified in place inside the throwaway wallet-engine checkout. Run it from
that checkout root, or pass the manifest path as the first argument.

The script is idempotent: it reports that nothing was pinned to relax when
the requirement is already a range.
"""

import os
import re
import sys

manifest = sys.argv[1] if len(sys.argv) > 1 else 'Cargo.toml'

# `serde = "=1.0.229"` and `serde = { version = "=1.0.229", ... }`, but not
# `serde_json = "=1.0.157"` and not requirements that are already ranges.
pattern = re.compile(
    r'(serde\s*=\s*(?:\{[^}]*version\s*=\s*)?)"=([0-9][^"]*)"'
)


def main():
    if not os.path.exists(manifest):
        print('[error] {} not found'.format(manifest))
        return 1
    with open(manifest, encoding='utf-8') as file:
        before = file.read()
    after = pattern.sub(lambda m: m.group(1) + '"' + m.group(2) + '"', before)
    if after == before:
        print('[ok] wallet-engine: serde is not pinned to an exact version')
        return 0
    with open(manifest, 'w', encoding='utf-8', newline='') as file:
        file.write(after)
    for line in after.splitlines():
        if re.match(r'\s*serde\s*=', line):
            print('[ok] wallet-engine: ' + line.strip())
    return 0


if __name__ == '__main__':
    sys.exit(main())
