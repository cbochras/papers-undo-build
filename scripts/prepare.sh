#!/usr/bin/env bash
# Prepare an rpmbuild tree for a patched Papers 51.1 (Fedora 45):
#   - Fedora dist-git papers.spec at a pinned commit (papers-51.1-1.fc45)
#   - checksum-verified upstream tarball and Fedora vendor tarball
#   - our patches added as Patch1001.. lines
#   - Release set to 1%{?dist}.yb4, explicit changelog entry
#
# Usage: scripts/prepare.sh [OUTPUT_DIR]     (default: ./build)
# Needs: bash, git, curl, python3, sha256sum or shasum.
# Result: OUTPUT_DIR/rpmbuild/{SPECS,SOURCES}, ready for `rpmbuild -ba`.
set -euo pipefail

# ---- pinned inputs --------------------------------------------------------
DISTGIT_URL="https://src.fedoraproject.org/rpms/papers.git"
# "Update to 51.1" (papers-51.1-1.fc45), origin/f45 HEAD when this was written
DISTGIT_COMMIT="6e8b6e50a5ba87832b0ce7c355a4a1cffba251a9"

TARBALL="papers-51.1.tar.xz"
TARBALL_URL="https://download.gnome.org/sources/papers/51/${TARBALL}"
# Published by GNOME next to the tarball (papers-51.1.sha256sum)
TARBALL_SHA256="ac0db229883b3d2aacbbda1700dc12aa69716664df201120926096f066e4796b"
# Fedora dist-git `sources` file, checked against the clone below
TARBALL_SHA512="835f28d9c01a59a720c2dba4cd8fdb5b7c97a4cfbdad97023eccb5069ba0e04a573f4a742a3ae019a19d3459cbca6d36fa43fe68a1ca52efb100001c5cb70895"

# The spec lists a vendor tarball as Source1 (only used by bundled_rust_deps
# builds, i.e. RHEL). rpmbuild wants the file present, so fetch it from the
# Fedora lookaside cache and verify it.
VENDOR="papers-51.1-vendor.tar.xz"
VENDOR_SHA512="cbe77ffd6d9fd0e2eef6672b3b9a33db71e4307b1096642d2ff96556e38c6a616d65a04a7a7fed5ee312b4aa2acc8ac52f666a7ef7d37ea93f9c2caf8ce577b6"
VENDOR_URL="https://src.fedoraproject.org/repo/pkgs/rpms/papers/${VENDOR}/sha512/${VENDOR_SHA512}/${VENDOR}"

RELEASE_LINE='Release:        1%{?dist}.yb4'
CHANGELOG_VERSION="51.1-1.yb4"
# ---------------------------------------------------------------------------

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-$here/build}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
top="$out/rpmbuild"
work="$out/work"

sum() { # sum ALGO FILE
	if command -v "sha$1sum" >/dev/null 2>&1; then
		"sha$1sum" "$2" | cut -d' ' -f1
	else
		shasum -a "$1" "$2" | cut -d' ' -f1
	fi
}
verify() { # verify ALGO EXPECTED FILE
	local got
	got="$(sum "$1" "$3")"
	if [ "$got" != "$2" ]; then
		echo "sha$1 mismatch for $3" >&2
		echo "  expected $2" >&2
		echo "  got      $got" >&2
		exit 1
	fi
	echo "ok: sha$1 $(basename "$3")"
}

rm -rf "$top" "$work"
mkdir -p "$top/SOURCES" "$top/SPECS" "$work"

# 1. dist-git at the pinned commit
git init -q "$work/distgit"
git -C "$work/distgit" remote add origin "$DISTGIT_URL"
git -C "$work/distgit" fetch -q --depth 1 origin "$DISTGIT_COMMIT"
git -C "$work/distgit" checkout -q --detach FETCH_HEAD
test "$(git -C "$work/distgit" rev-parse HEAD)" = "$DISTGIT_COMMIT"
echo "ok: dist-git at $DISTGIT_COMMIT"

# the dist-git `sources` file must agree with our pinned sha512 values
grep -qF "SHA512 ($TARBALL) = $TARBALL_SHA512" "$work/distgit/sources"
grep -qF "SHA512 ($VENDOR) = $VENDOR_SHA512" "$work/distgit/sources"

# 2. tarballs
curl -fsSL --retry 3 -o "$top/SOURCES/$TARBALL" "$TARBALL_URL"
verify 256 "$TARBALL_SHA256" "$top/SOURCES/$TARBALL"
verify 512 "$TARBALL_SHA512" "$top/SOURCES/$TARBALL"
curl -fsSL --retry 3 -o "$top/SOURCES/$VENDOR" "$VENDOR_URL"
verify 512 "$VENDOR_SHA512" "$top/SOURCES/$VENDOR"

# 3. Fedora's own patch(es) and ours
cp "$work"/distgit/*.patch "$top/SOURCES/"
ours=("$here"/patches/*.patch)
for p in "${ours[@]}"; do
	cp "$p" "$top/SOURCES/"
done

# 4. spec: Release, Patch lines, changelog
export SPEC_IN="$work/distgit/papers.spec"
export SPEC_OUT="$top/SPECS/papers.spec"
export RELEASE_LINE CHANGELOG_VERSION
export PATCH_FILES
PATCH_FILES="$(for p in "${ours[@]}"; do basename "$p"; done)"
export CL_NAME="${CHANGELOG_NAME:-$(git config user.name 2>/dev/null || echo 'Yoga Book build')}"
export CL_MAIL="${CHANGELOG_EMAIL:-$(git config user.email 2>/dev/null || echo 'nobody@localhost')}"
export CL_DATE
CL_DATE="$(LC_ALL=C date -u '+%a %b %d %Y')"

python3 - <<'PY'
import os, re, sys

spec = open(os.environ["SPEC_IN"]).read()

# Release: %autorelease needs rpmautospec and git history; use a fixed value
# that sorts above 1.fc45 and below any later Fedora build/version.
spec, n = re.subn(r"(?m)^Release:\s+%autorelease\s*$", os.environ["RELEASE_LINE"], spec)
if n != 1:
    sys.exit("Release: %autorelease not found exactly once")

# Patches: Fedora's is the unnumbered `Patch:` line (becomes Patch0).
# %autosetup -p1 in %prep applies every PatchN: automatically, no %patch needed.
m = re.search(r"(?m)^Patch:\s+0001-bump-formatx-dependency-from-0\.2-to-0\.4\.patch\s*$", spec)
if not m:
    sys.exit("anchor Patch: line not found")
if "%autosetup -p1" not in spec or re.search(r"(?m)^%patch", spec):
    sys.exit("unexpected %prep: expected %autosetup -p1 and no %patch macros")
files = os.environ["PATCH_FILES"].split()
lines = ["# Touch UI: Undo/Redo buttons, movable and reorderable annotation toolbar, #707 guard"]
for i, f in enumerate(files):
    lines.append("Patch%d:%s%s" % (1001 + i, " " * (16 - len("Patch%d:" % (1001 + i))), f))
spec = spec[: m.end()] + "\n" + "\n".join(lines) + spec[m.end():]

# Changelog: %autochangelog needs rpmautospec and the dist-git history.
entry = (
    "* {date} {name} <{mail}> - {ver}\n"
    "- Add Undo and Redo buttons to the annotation toolbar\n"
    "- Make the annotation toolbar vertical and touch-sized\n"
    "- Make the annotation toolbar freely movable from a full-width drag handle\n"
    "- Let the user reorder the annotation toolbar buttons by long press and drag, with a reset option\n"
    "- Do not register undo for removed attachment annotations (upstream #707)\n"
).format(date=os.environ["CL_DATE"], name=os.environ["CL_NAME"],
         mail=os.environ["CL_MAIL"], ver=os.environ["CHANGELOG_VERSION"])
spec, n = re.subn(r"(?m)^%autochangelog\s*$", lambda _: entry.rstrip("\n"), spec)
if n != 1:
    sys.exit("%autochangelog not found exactly once")

open(os.environ["SPEC_OUT"], "w").write(spec.rstrip("\n") + "\n")
PY

echo
echo "Prepared: $top"
grep -n '^Release:\|^Patch[0-9]*:' "$SPEC_OUT"
if command -v rpmdev-vercmp >/dev/null 2>&1; then
	for pair in "0:51.1-1.fc45.yb1 0:51.1-1.fc45.yb4" "0:51.1-1.fc45.yb3 0:51.1-1.fc45.yb4" "0:51.1-1.fc45 0:51.1-1.fc45.yb4" "0:51.1-1.fc45.yb4 0:51.2-1.fc45" "0:51.1-1.fc45.yb4 0:51.1-2.fc45"; do
		# shellcheck disable=SC2086
		rpmdev-vercmp $pair || true
	done
fi
