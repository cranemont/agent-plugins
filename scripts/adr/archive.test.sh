#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/../.." && pwd)
skill=$repo_root/plugins/adr/skills/adr
adr=$skill/scripts/adr.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export ADR_DIR="$work/project with spaces/docs/adr"
mkdir -p "$ADR_DIR/archive"
cd "$ADR_DIR"
cp "$skill/references/repo-readme.md" README.md

"$adr" new first 첫결정
"$adr" new second 후속결정
awk '{print} /^id:/ {print "superseded_by: adr-0002"}' 0001-first.md > first.tmp
mv first.tmp 0001-first.md
mv 0002-second.md archive/
"$adr" index
"$adr" check

grep -Fq '[adr-0002](archive/0002-second.md)' README.md
if grep -q '^| \[0002\]' README.md; then
  echo 'error: 보관한 ADR이 인덱스 행에 남았다' >&2
  exit 1
fi

mv 0001-first.md archive/
"$adr" new third 다음결정
test -f 0003-third.md
"$adr" check
