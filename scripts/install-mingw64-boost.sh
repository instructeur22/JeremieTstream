#!/usr/bin/env bash
# MSYS2 dropped boost from the MINGW64 repo index in December 2026 while
# phasing out MINGW64 in favor of UCRT64/CLANG64. Install the last MINGW64
# boost + boost-libs packages directly from repo.msys2.org, pinned by SHA-256
# (same pattern as install-mingw64-libtorrent.sh).
set -euo pipefail

if [ "${MSYSTEM:-}" != MINGW64 ] || [ "${MINGW_PREFIX:-}" != /mingw64 ]; then
    echo 'This script requires the MSYS2 MINGW64 environment' >&2
    exit 1
fi

BOOST_LIBS_PKG=mingw-w64-x86_64-boost-libs-1.93.0-2-any.pkg.tar.zst
BOOST_LIBS_SHA256=ae1316c5d77eb1326e862fe8ae8656eb710bae364aa3f1a474b7892a02f43c34
BOOST_PKG=mingw-w64-x86_64-boost-1.93.0-2-any.pkg.tar.zst
BOOST_SHA256=382d0e74cb504b3c09f903fe15b960f96e07c89e59c46f593be66044b9bfda46

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

fetch() { # url out sha256
    curl --fail --location --retry 3 --silent --show-error --output "$2" "$1" &&
        printf '%s  %s\n' "$3" "$2" | sha256sum --check --quiet -
}

fetch "https://repo.msys2.org/mingw/mingw64/$BOOST_LIBS_PKG" "$WORK_DIR/$BOOST_LIBS_PKG" "$BOOST_LIBS_SHA256"
fetch "https://repo.msys2.org/mingw/mingw64/$BOOST_PKG" "$WORK_DIR/$BOOST_PKG" "$BOOST_SHA256"

pacman -U --noconfirm --needed "$WORK_DIR/$BOOST_LIBS_PKG" "$WORK_DIR/$BOOST_PKG"
test -f "$MINGW_PREFIX/include/boost/version.hpp" ||
    { echo "boost/version.hpp missing from $MINGW_PREFIX/include" >&2; exit 1; }
