#!/bin/sh
# This code was generated with AI (Claude by Anthropic). MIT License, see LICENSE and README.
# release.sh: publish a version. First describe it in CHANGELOG.md under "## X.Y.Z (date)" and commit; then
#   tools/release.sh X.Y.Z
# tags the commit, pushes it and makes a GitHub release with a download (needs git and gh, signed in).
cd "$(dirname "$0")/.." || exit 1
V=$1
echo "$V" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$' || { sed -n '3,5p' "$0"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Commit your changes first."; exit 1; }
git rev-parse -q --verify "refs/tags/v$V" >/dev/null && { echo "v$V exists already."; exit 1; }
tools/check.sh || exit 1
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
awk -v h="## $V " 'index($0, h) == 1 {f=1; next} /^## /{f=0} f' CHANGELOG.md > "$T/notes.md"
grep -q '[^[:space:]]' "$T/notes.md" || { echo "CHANGELOG.md says nothing about $V."; exit 1; }
git archive --prefix="tikka-$V/" -o "$T/tikka-$V.tar.gz" HEAD || exit 1
git tag -a "v$V" -m "Tikka $V" && git push -q origin HEAD "v$V" || exit 1
gh release create "v$V" "$T/tikka-$V.tar.gz" --verify-tag --title "Tikka $V" --notes-file "$T/notes.md"
