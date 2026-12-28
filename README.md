![GitHub Downloads (all assets, all releases)](https://img.shields.io/github/downloads/dariogriffo/golang-debian/total)
![GitHub Downloads (all assets, latest release)](https://img.shields.io/github/downloads/dariogriffo/golang-debian/latest/total)
![GitHub Release](https://img.shields.io/github/v/release/dariogriffo/golang-debian)
![GitHub Release Date](https://img.shields.io/github/release-date/dariogriffo/golang-debian)

<h1>
   <p align="center">
     <a href="https://go.dev/"><img src="https://github.com/dariogriffo/golang-debian/blob/main/golang-logo.svg" alt="Go Logo" width="128" style="margin-right: 20px"></a>
     <a href="https://www.debian.org/"><img src="https://github.com/dariogriffo/golang-debian/blob/main/debian-logo.png" alt="Debian Logo" width="104" style="margin-left: 20px"></a>
     <br>Go for Debian
   </p>
</h1>
<p align="center">
 The latest stable Go toolchain, packaged exactly like Debian's own golang-go.
</p>

# Go for Debian

This repository contains build scripts to produce the _unofficial_ Debian packages
(.deb) for [Go](https://go.dev/) hosted at [deb.griffo.io](https://deb.griffo.io)

It reproduces Debian's own package split, names and file layout, so
`apt upgrade` replaces the distribution's Go cleanly and everything that
depends on `golang-go`, `golang-any` or `golang-src` keeps working:

| Package | From Debian's source | What it is |
|---------|----------------------|------------|
| `golang-go`, `golang-src`, `golang-doc`, `golang`, `golang-any` | golang-defaults | dependency packages pointing at the current minor, `/usr/bin/go`, `/usr/bin/gofmt` and `/usr/lib/go` links, man pages |
| `golang-1.XX-go`, `golang-1.XX-src`, `golang-1.XX-doc`, `golang-1.XX` | golang-1.XX | the toolchain in `/usr/lib/go-1.XX`, the standard library sources in `/usr/share/go-1.XX`, the docs |

`sudo apt install golang-go` is all most people need.

**Only the latest Go minor is kept.** When Go 1.(XX+1) comes out, `golang-go`
moves to `golang-1.(XX+1)-go` and the `golang-1.XX-*` packages leave this
mirror. `apt upgrade` (or `apt-get dist-upgrade`; plain `apt-get upgrade`
holds `golang-go` back because it pulls in new packages, as with Debian's own
minor transitions) installs the new minor; the old `golang-1.XX-*` packages
stay installed until `apt autoremove`.

Versions: `golang-defaults` packages use Debian's epoch, `2:<go version>-<build>~griffo`,
which sorts above the archive's `2:1.XX~N` (and backports' `~bpoNN+N`) for the
same minor and below a newer minor from the archive. The `golang-1.XX-*`
packages are `<go version>-<build>~griffo`: newer than any Debian/Ubuntu build of
an older patch release, and below Debian's own `<same version>-1`.

### Where the files come from

The toolchain is the Go project's own release build: `go<ver>.linux-<arch>.tar.gz`
from [go.dev/dl](https://go.dev/dl/), checked against the published SHA-256
and shipped byte for byte (Go's release builds are reproducible). The source
package's orig tarball is upstream's `go<ver>.src.tar.gz`, which fills
`golang-1.XX-src` and `golang-1.XX-doc`. The man pages come from Debian's
golang-defaults. `go.env` is upstream's, unchanged, as in Debian:
`GOPROXY=https://proxy.golang.org,direct`, `GOSUMDB=sum.golang.org`,
`GOTOOLCHAIN=auto`; telemetry stays at Go's default (`local`, nothing uploaded).

Two build-time defaults differ from Debian's compiled toolchain: on i386 Go's
default is `GO386=sse2` (Debian builds with `softfloat`), and the cgo
cross-compiler defaults (`CC_FOR_linux_<arch>`) aren't baked in, so cross
builds with cgo need `CC=<triplet>-gcc`. arm64 doesn't depend on
`binutils-gold`: Go only uses gold with GNU ld older than 2.36, and every
supported suite ships 2.38 or newer.

Currently supported distros:
- Debian: Bookworm (12), Trixie (13), Forky (14), Sid
- Ubuntu: Jammy (22.04), Noble (24.04), Questing (25.10), Resolute (26.04), Stonking (26.10)

Supported architectures (the ones Debian builds Go for):
- amd64, arm64, armhf (upstream's armv6l build, GOARM=6 like Debian's), i386,
  ppc64el, s390x, riscv64, loong64
- Ubuntu has no i386 or loong64 here; Bookworm has no riscv64 or loong64.

This is an unofficial community project to provide a package that's easy to
install on Debian. If you're looking for the Go source code, see
[golang/go](https://github.com/golang/go).

## Install/Update

📖 **Step-by-step install guide:** [Debian](https://deb.griffo.io/install-latest-golang-in-debian.html) · [Ubuntu](https://deb.griffo.io/install-latest-golang-in-ubuntu.html)

### The Debian way

> ⚠️ **apt access requires a yearly subscription**
> ([deb.griffo.io](https://deb.griffo.io)). To use this tool for free, download
> the .deb files from the [Releases](https://github.com/dariogriffo/golang-debian/releases) page
> and install them manually (see below).

```sh
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://deb.griffo.io/EA0F721D231FDD3A0A17B9AC7808B4DD62C41256.asc | sudo gpg --dearmor --yes -o /etc/apt/keyrings/deb.griffo.io.gpg
echo "deb [signed-by=/etc/apt/keyrings/deb.griffo.io.gpg] https://deb.griffo.io/apt $(lsb_release -sc 2>/dev/null) main" | sudo tee /etc/apt/sources.list.d/deb.griffo.io.list
sudo apt update
sudo apt install -y golang-go
```

### Manual Installation

1. Download `golang-go`, `golang-src`, `golang-1.XX-go` (your architecture)
   and `golang-1.XX-src` (`all`) from the
   [Releases](https://github.com/dariogriffo/golang-debian/releases) page.
2. Install them together:

```sh
sudo apt install ./golang-go_*.deb ./golang-src_*.deb ./golang-1.*-go_*.deb ./golang-1.*-src_*.deb
```

## Building

```sh
./build.sh <go_version> <build_version> <architecture|all>
# Example: ./build.sh 1.27.5 1 all
```

`build_src.sh` makes the two source packages (`golang-1.XX` and
`golang-defaults`); `build_debian.sh` builds every binary package from them
with debhelper in a Debian bookworm container. The arch:all packages are
always built; `all` builds the eight architectures.

## Disclaimer

- This repo is not open for issues related to Go. This repo is only for _unofficial_ Debian packaging.
