#!/bin/bash
# build_debian.sh <go_version> <build_version> [architecture|all]
#
# Builds every binary package of one release from the source packages that
# build_src.sh makes (run first if they're missing), with debhelper inside the
# Dockerfile's bookworm image, so the Docker path and the source path are the
# same build:
#   arch all:    golang-<minor>, golang-<minor>-src, golang-<minor>-doc,
#                golang-src, golang-doc
#   per arch:    golang-<minor>-go, golang-go, golang, golang-any
set -euo pipefail

golang_VERSION=${1:-}
BUILD_VERSION=${2:-}
ARCH=${3:-amd64}

ARCHITECTURES=(amd64 arm64 armhf i386 loong64 ppc64el riscv64 s390x)

if [ -z "$golang_VERSION" ] || [ -z "$BUILD_VERSION" ]; then
    echo "Usage: $0 <go_version> <build_version> [architecture]"
    echo "Example: $0 1.27.5 1 arm64"
    echo "Example: $0 1.27.5 1 all    # Build for all architectures"
    echo "Supported architectures: ${ARCHITECTURES[*]}, all"
    exit 1
fi

if [ "$ARCH" = "all" ]; then
    BUILD_ARCHES="${ARCHITECTURES[*]}"
else
    case " ${ARCHITECTURES[*]} " in
        *" $ARCH "*) BUILD_ARCHES="$ARCH" ;;
        *) echo "❌ Unsupported architecture: $ARCH"; exit 1 ;;
    esac
fi

MINOR=$(echo "$golang_VERSION" | cut -d. -f1,2)
FULL_VERSION="${golang_VERSION}-${BUILD_VERSION}~griffo"
GO_DSC="golang-${MINOR}_${FULL_VERSION}.dsc"
DEF_DSC="golang-defaults_${FULL_VERSION}.dsc"

if [ ! -f "$GO_DSC" ] || [ ! -f "$DEF_DSC" ]; then
    ./build_src.sh "$golang_VERSION" "$BUILD_VERSION"
fi

docker build . -t golang-debian-builder

# Work outside the repo (the container writes there), as the calling user.
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
cp "$GO_DSC" "golang-${MINOR}_${FULL_VERSION}.debian.tar.xz" "golang-${MINOR}_${golang_VERSION}.orig.tar.gz" \
   "$DEF_DSC" "golang-defaults_${FULL_VERSION}.debian.tar.xz" "golang-defaults_${golang_VERSION}.orig.tar.gz" \
   "$WORK"/

echo "🚀 Building golang-${MINOR} ${FULL_VERSION} for: all ${BUILD_ARCHES}"
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$WORK:/build" -w /build \
    golang-debian-builder bash -euo pipefail -c '
        GO_DSC=$1; DEF_DSC=$2; shift 2
        dpkg-source -x "$GO_DSC" go && dpkg-source -x "$DEF_DSC" defaults
        for tree in go defaults; do
            (cd "$tree" && dpkg-buildpackage -A -us -uc)
            for a in "$@"; do
                (cd "$tree" && dpkg-buildpackage -B -a"$a" -d -us -uc)
            done
        done
    ' build "$GO_DSC" "$DEF_DSC" $BUILD_ARCHES

cp "$WORK"/*.deb .
echo "🎉 Built:"
ls -la golang*_"${golang_VERSION}"-"${BUILD_VERSION}"~griffo_*.deb
