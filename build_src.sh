#!/bin/bash
# build_src.sh <go_version> <build_version>
#
# Creates the two source packages of one release, like Debian's split:
#   golang-<minor>_<ver>-<build>~griffo     (orig = upstream go<ver>.src.tar.gz)
#   golang-defaults_<ver>-<build>~griffo    (Version 2:<ver>-<build>~griffo, Debian's
#                                           epoch; orig = the man pages in defaults/man)
# and writes debian/upstream-sha256sums into golang-<minor> from go.dev/dl, so
# its debian/rules can verify the per-arch release tarball it downloads.
set -euo pipefail

golang_VERSION=${1:-}
BUILD_VERSION=${2:-}

if [ -z "$golang_VERSION" ] || [ -z "$BUILD_VERSION" ]; then
    echo "Usage: $0 <go_version> <build_version>"
    echo "Example: $0 1.27.5 1"
    exit 1
fi
if ! [[ "$golang_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "❌ Expected a stable Go version like 1.27.5, got '$golang_VERSION'"
    exit 1
fi

MINOR=$(echo "$golang_VERSION" | cut -d. -f1,2)
FULL_VERSION="${golang_VERSION}-${BUILD_VERSION}~griffo"
GO_PKG="golang-${MINOR}"
REPO_URL="https://github.com/dariogriffo/golang-debian/releases/download"
# Debian arch:tarball arch, the eight Debian builds golang-X.Y-go for
GO_ARCHES="amd64 arm64 armv6l 386 loong64 ppc64le riscv64 s390x"

# Reuse the orig tarball of an earlier <ver>+<N> release on a build bump: the
# pool holds one per upstream version and reprepro refuses a different one.
reuse_orig() {
    local orig=$1 b
    [ -f "$orig" ] && return 0
    for ((b = BUILD_VERSION - 1; b >= 1; b--)); do
        if wget -q "${REPO_URL}/${golang_VERSION}%2B${b}/${orig}" -O "$orig"; then
            echo "  Reusing $orig from release ${golang_VERSION}+${b}"
            return 0
        fi
        rm -f "$orig"
    done
    return 1
}

# --- checksums of every tarball this release uses, from go.dev/dl ----------
SUMS=$(mktemp)
trap 'rm -f "$SUMS"' EXIT
wget -q -O - 'https://go.dev/dl/?mode=json&include=all' \
  | jq -r --arg v "go${golang_VERSION}" \
      '.[] | select(.version == $v) | .files[]
       | select((.os == "linux" and .kind == "archive") or .kind == "source")
       | "\(.sha256)  \(.filename)"' > "$SUMS"
for a in $GO_ARCHES; do
    grep -qE "  go${golang_VERSION}\.linux-${a}\.tar\.gz$" "$SUMS" \
        || { echo "❌ go.dev/dl lists no go${golang_VERSION}.linux-${a}.tar.gz"; exit 1; }
done
SRC_SHA=$(awk -v f="go${golang_VERSION}.src.tar.gz" '$2 == f {print $1}' "$SUMS")
[ -n "$SRC_SHA" ] || { echo "❌ go.dev/dl lists no go${golang_VERSION}.src.tar.gz"; exit 1; }

# --- golang-<minor> ---------------------------------------------------------
ORIG="${GO_PKG}_${golang_VERSION}.orig.tar.gz"
if ! reuse_orig "$ORIG"; then
    echo "Downloading go${golang_VERSION}.src.tar.gz..."
    wget -q "https://go.dev/dl/go${golang_VERSION}.src.tar.gz" -O "$ORIG"
fi
echo "${SRC_SHA}  ${ORIG}" | sha256sum -c -

BUILD_DIR="${GO_PKG}-${golang_VERSION}"
rm -rf "$BUILD_DIR" go
tar -xf "$ORIG"
[ -f go/VERSION ] || { echo "❌ Unexpected orig layout: go/VERSION not found"; exit 1; }
[ "$(head -n1 go/VERSION)" = "go${golang_VERSION}" ] || { echo "❌ orig is not go${golang_VERSION}"; exit 1; }
mv go "$BUILD_DIR"
cp -r debian "$BUILD_DIR/"
(
    cd "$BUILD_DIR/debian"
    for f in golang-X.Y-*; do mv "$f" "golang-${MINOR}-${f#golang-X.Y-}"; done
    sed -i "s/X\.Y/${MINOR}/g" control rules copyright golang-"${MINOR}"-*
    grep -v '^#' "$SUMS" | grep -E '\.linux-' > upstream-sha256sums
)
cat > "$BUILD_DIR/debian/changelog" << EOF2
${GO_PKG} (${FULL_VERSION}) stable; urgency=medium

  * New upstream release ${golang_VERSION}, from the Go project's release
    tarballs on go.dev/dl, in Debian's ${GO_PKG} package layout.

 -- Dario Griffo <dariogriffo@gmail.com>  $(date -R)
EOF2
dpkg-source -b "$BUILD_DIR"
rm -rf "$BUILD_DIR"

# --- golang-defaults --------------------------------------------------------
DORIG="golang-defaults_${golang_VERSION}.orig.tar.gz"
DBUILD_DIR="golang-defaults-${golang_VERSION}"
rm -rf "$DBUILD_DIR"
if ! reuse_orig "$DORIG"; then
    mkdir -p "$DBUILD_DIR"
    cp -r defaults/man "$DBUILD_DIR/"
    tar --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner \
        -cf - "$DBUILD_DIR" | gzip -9n > "$DORIG"
    rm -rf "$DBUILD_DIR"
fi
tar -xf "$DORIG"
cp -r defaults/debian "$DBUILD_DIR/"
cat > "$DBUILD_DIR/debian/changelog" << EOF2
golang-defaults (2:${FULL_VERSION}) stable; urgency=medium

  * Point golang-go, golang-src, golang-doc, golang and golang-any at
    ${GO_PKG} ${golang_VERSION}.

 -- Dario Griffo <dariogriffo@gmail.com>  $(date -R)
EOF2
dpkg-source -b "$DBUILD_DIR"
rm -rf "$DBUILD_DIR"

echo ""
echo "Source packages created:"
ls -la "${GO_PKG}_${golang_VERSION}"* "golang-defaults_${golang_VERSION}"*
