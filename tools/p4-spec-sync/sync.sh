#!/usr/bin/env bash
# Regenerate spectec/specs/p4 from an upstream P4-SpecTec revision.
#
# Usage: tools/p4-spec-sync/sync.sh <upstream clone> <revision>
#
# The clone is only read: its spec is exported with `git archive`.
set -euo pipefail

if [ $# -ne 2 ]; then
  echo "usage: $0 <upstream clone> <revision>" >&2
  exit 2
fi

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
spec=$repo/spectec/specs/p4
upstream=$1
rev=$(git -C "$upstream" rev-parse --verify "$2^{commit}")

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Export upstream's spec as $work/spec.
git -C "$upstream" archive "$rev" spec | tar -x -C "$work"

# 1. Restore the index, slice, divisor and iteration guards that upstream
#    removed in 483780c3c, since it generates them and SpecTecX does not.
#    This runs before conversion, which removes the rulegroup lines and
#    their indentation that the hunks' context contains.
(cd "$work" && git apply "$here/patches/guards.patch")

# 2. Convert upstream's notation to SpecTecX's.
out=$work/out/spectec/specs/p4
python3 -I "$here/convert_upstream_spec.py" "$work/spec" "$out"

# 3. Replace upstream's $print_ with explicit name helpers.
(cd "$work/out" && git apply "$here/patches/name-helpers.patch")

# 4. Leave out the v1model (9.A) and PSA (9.C) architectures, which are not
#    ported yet. The spec's dune installs every *.spectec file.
rm -rf "$out"/9-arch/9.A-* "$out"/9-arch/9.C*

# 5. Keep spectecx's own rules for the extern-call relations, which
#    upstream implements in Rust.
own=8-dynamic/8.11-eval-extern.spectec
if [ -e "$out/$own" ]; then
  echo "upstream now has $own; resolve the clash by hand" >&2
  exit 1
fi
cp "$spec/$own" "$out/$own"

# 6. Replace the section directories, keeping dune and p4.spec.
rm -rf "$spec"/[0-9]-*
cp -R "$out"/. "$spec"/

echo "synced spectec/specs/p4 to upstream $rev"
