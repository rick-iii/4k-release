#!/bin/sh
# post-build.sh — buildroot post-build hook for the RICKIII external tree.
# Compiles the tiny pass-indicator program with the buildroot target gcc
# and installs it into the rootfs.
#
# buildroot invokes this with $1 = TARGET_DIR.  HOST_DIR is exported (see
# package/Makefile.in EXTRA_ENV comment about user-supplied hooks), but
# TARGET_CROSS is only a make variable and is NOT in the post-build
# environment, so derive the cross-compiler prefix from HOST_DIR instead of
# relying on ${TARGET_CROSS}.  The buildroot internal toolchain prefixes its
# binaries with the GNU target name (e.g. mips64el-buildroot-linux-uclibc-).
set -e

TARGET_DIR="$1"
HERE="$(cd "$(dirname "$0")" && pwd)"

# Locate the cross gcc: prefer an explicit TARGET_CROSS, else find the
# buildroot internal-toolchain wrapper from the exported HOST_DIR.
if [ -n "${TARGET_CROSS:-}" ] && command -v "${TARGET_CROSS}gcc" >/dev/null 2>&1; then
    CC="${TARGET_CROSS}gcc"
else
    CC="$(ls "$HOST_DIR"/bin/*-gcc 2>/dev/null | grep -vE 'gcc-ar|gcc-nm|gcc-ranlib|gcc-' | head -1)"
    [ -n "$CC" ] || { echo "RICKIII post-build: no cross gcc under \$HOST_DIR/bin" >&2; exit 1; }
fi

echo "RICKIII post-build: compiling pass_magic for the rootfs (CC=$CC)"
"$CC" -static -O2 -Wall -o "${TARGET_DIR}/usr/bin/pass_magic" \
    "${HERE}/pass_magic.c"
