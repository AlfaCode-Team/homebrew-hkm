#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# bump.sh — point Formula/hkm.rb at a kernel release.
#
#   ./tools/bump.sh                       # the latest published release
#   ./tools/bump.sh 1.24.2                # a specific one
#   ./tools/bump.sh 1.24.2 dist/x.tar.gz  # sha256 from a local file, for testing
#
# Rewrites `url` and `sha256` in place and nothing else. The version is not
# stated separately in the formula — Homebrew reads it back out of the URL.
#
# WHY THIS EXISTS
# ---------------
# A tap formula pins an exact tarball by digest, so it goes stale the instant a
# release ships — and a stale formula does not fail loudly, it installs the
# PREVIOUS version and looks like it worked. The bump workflow runs this so the
# pin is a build product, not something a human has to remember.
#
# WHERE THE DIGEST COMES FROM
# ---------------------------
# The releases API reports a `digest` per asset, so the normal path needs no
# download at all. That field is comparatively new, so when it is absent (an
# older release, or an API that has not filled it in yet) the script falls back
# to fetching the asset and hashing the bytes. Both paths hash the same object;
# the fast one just trusts GitHub to have done it already.
# ---------------------------------------------------------------------------
set -euo pipefail

REPO="${HKM_REPO:-AlfaCode-Team/hkm-kernel}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORMULA="${HKM_FORMULA:-$HERE/../Formula/hkm.rb}"

die() { printf 'bump: %s\n' "$*" >&2; exit 1; }
api() { gh api "$@"; }

VERSION="${1:-}"
LOCAL="${2:-}"

if [ -z "$VERSION" ]; then
  VERSION="$(api "repos/$REPO/releases/latest" --jq '.tag_name')" \
    || die "could not read the latest release of $REPO"
fi
VERSION="${VERSION#v}"
[ -n "$VERSION" ] || die "no version to pin"

NAME="hkm-kernel-${VERSION}-macos-universal.tar.gz"
URL="https://github.com/$REPO/releases/download/v${VERSION}/${NAME}"

if [ -n "$LOCAL" ]; then
  [ -f "$LOCAL" ] || die "no such file: $LOCAL"
  SHA="$(shasum -a 256 "$LOCAL" | cut -d' ' -f1)"
  # A local build is only a stand-in for the real asset — say so, so a
  # hand-run test bump is never mistaken for a release pin.
  printf 'note: sha256 taken from %s, NOT from the published asset\n' "$LOCAL" >&2
  URL="${HKM_URL_OVERRIDE:-$URL}"
else
  SHA="$(api "repos/$REPO/releases/tags/v$VERSION" \
           --jq ".assets[] | select(.name == \"$NAME\") | .digest // empty" 2>/dev/null \
         | sed 's/^sha256://')" || SHA=""

  if [ -z "$SHA" ]; then
    printf 'bump: no digest from the API for %s — downloading to hash it\n' "$NAME" >&2
    TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
    curl -fsSL "$URL" -o "$TMP/$NAME" || die "could not download $URL"
    SHA="$(shasum -a 256 "$TMP/$NAME" | cut -d' ' -f1)"
  fi
fi

[ "${#SHA}" -eq 64 ] || die "bad sha256 for v$VERSION: '$SHA'"
[ -f "$FORMULA" ] || die "no formula at $FORMULA"

# Anchored to the leading two spaces of the DSL call so the identical strings
# inside the header comment and the caveats are never touched.
TMPF="$(mktemp)"
URL="$URL" SHA="$SHA" awk '
  /^  url "/    { print "  url \"" ENVIRON["URL"] "\"";   next }
  /^  sha256 "/ { print "  sha256 \"" ENVIRON["SHA"] "\""; next }
  { print }
' "$FORMULA" > "$TMPF"

# Both lines must have been found — a silent no-op here is exactly the stale
# pin this script exists to prevent.
for field in url sha256; do
  grep -q "^  $field \"" "$TMPF" || die "formula has no '$field' line to rewrite"
done
grep -q "^  sha256 \"$SHA\"" "$TMPF" || die "sha256 rewrite did not take"
grep -q "^  url \".*/v$VERSION/\?.*\"" "$TMPF" || die "url rewrite did not take"

mv "$TMPF" "$FORMULA"
printf 'bump: %s -> %s\n  %s\n  sha256 %s\n' "$(basename "$FORMULA")" "$VERSION" "$URL" "$SHA"
