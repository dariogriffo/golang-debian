# Build environment only: build_debian.sh runs dpkg-buildpackage on the two
# source packages from build_src.sh inside it, as the calling user. bookworm is
# the oldest suite, so its dpkg-deb -Zxz output is readable everywhere.
FROM debian:bookworm

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      build-essential debhelper dh-exec dpkg-dev wget ca-certificates \
 && rm -rf /var/lib/apt/lists/*
