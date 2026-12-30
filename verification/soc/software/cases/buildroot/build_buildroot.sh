#!/usr/bin/env bash
# soc/software/cases/buildroot/build_buildroot.sh — build the Rick-III
# Linux kernel (with the buildroot initramfs rootfs embedded) for the SoC
# "buildroot" case, out-of-tree, parallel-safe.
#
# Source flow (same method as the "linux" case — spec + shared cache +
# per-case /tmp stage):
#   1. bin/fetch_source.bash (COMMON fetcher, RICKIII_HOME/bin on PATH)
#      downloads/verifies the buildroot release tarball described by
#      ./spec into a SHARED cache (flock-serialized) and stages a PRISTINE
#      copy in a PER-CASE /tmp dir.  The upstream buildroot tree is used
#      VERBATIM: every Rick-III customization (rickiii kernel config,
#      machine patch, fastfetch package, rootfs overlay + post-build
#      script) lives in the case's BR2_EXTERNAL tree, so the fetched
#      source is never modified.
#   2. configures + builds OUT-OF-TREE in $BUILDDIR:
#        * kernel  = linux-7.1.7 from the SHARED cache (the same tarball
#          the "linux" case fetches; $CACHE_DIR/linux-7.1.7.tar.xz) with
#          the machine patch + rickiii fpu defconfig + the buildroot
#          fragment (RD_GZIP, DEVMEM/STRICT_DEVMEM).
#        * rootfs  = buildroot initramfs: busybox + fastfetch + the
#          /etc/profile.d/rickiii.sh overlay (auto-login; fastfetch; the
#          pass_magic write to PA 0x10000000) + the post-build-compiled
#          pass_magic.  Embedded via BR2_TARGET_ROOTFS_INITRAMFS.
#   3. stamps the boot stub with the kernel entry + hexifies both images:
#        boot_stub.hex  -> boot RAM (PA 0x1FC00000, MEM_INIT_FILE)
#        vmlinux.hex    -> main RAM   (PA 0x00100000, MEM_INIT_FILE2)
#
# /tmp is PURE SCRATCH: $STAGE_DIR and $BUILDDIR default under
# /tmp/rickiii-soc/<case>/..., are recreated on every run, and are cleaned
# up when the run ends (trap EXIT).  Only the final images land in $OUTDIR.
#
# Outputs (into $OUTDIR):
#   vmlinux.bin        flat kernel+initramfs image (PA 0x00100000)
#   boot_stub.bin      boot stub (boot RAM PA 0x1FC00000)
#   boot_stub.hex, vmlinux.hex  $readmemh-ready images
#
# Usage:
#   build_buildroot.sh [OUTDIR] [RICKIII_HOME]
# Env:
#   BUILDDIR              out-of-tree buildroot scratch
#   CACHE_DIR             shared source cache ($RICKIII_HOME/.cache)
#   STAGE_DIR             pristine source scratch
#   TOOLCHAIN             cip bare-metal toolchain for the boot stub build
#   BR_SKIP_BUILD=1       reuse existing $OUTDIR images (verify-only)
#   BR_PERSIST=1          keep $BUILDDIR/$STAGE_DIR (no rm/cleanup) so an
#                         interrupted build can resume; use a dir on the
#                         shared filesystem (NOT /tmp — not durable here)
set -euo pipefail

OUTDIR="${1:-$(pwd)/out}"
RICKIII_HOME="${2:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../.." && pwd)}"
CASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CASE_NAME="$(basename "$CASE_DIR")"
EXT_DIR="$CASE_DIR/br2-external"

CACHE_DIR="${CACHE_DIR:-"$RICKIII_HOME/.cache"}"

SCRATCH="${TMPDIR:-/tmp}/rickiii-soc/${CASE_NAME}-$(date +%s)-$$-$RANDOM"
STAGE_DIR="${STAGE_DIR:-"$SCRATCH/stage"}"
BUILDDIR="${BUILDDIR:-"$SCRATCH/build"}"
if [ "${BR_PERSIST:-0}" != "1" ]; then
    cleanup() { rm -rf "$STAGE_DIR" "$BUILDDIR"; }
    trap cleanup EXIT
fi

BUILD_NJOBS="${BUILD_NJOBS:-$(nproc)}"
TOOLCHAIN="${TOOLCHAIN:-/hs_storage0/tools/toolchains/cip/20241220/bin}"
export PATH="$TOOLCHAIN:$PATH"

# Shared kernel tarball (the "linux" case caches it; fetch if missing).
KERNEL_TARBALL="$CACHE_DIR/linux-7.1.7.tar.xz"

echo "== Rick-III buildroot build ($CASE_NAME) =="
echo "  source cache: $CACHE_DIR"
echo "  build:        $BUILDDIR"
echo "  out:          $OUTDIR"
mkdir -p "$OUTDIR"

# Reuse previously built images.  The kernel + embedded initramfs rootfs are
# large and the full buildroot build is (a) slow and (b) needs the network for
# package fetches (which is unreliable here).  So if BOTH memory images and the
# kernel-entry stamp are already present, skip the rebuild entirely and just
# re-emit them.  FORCE_BUILD=1 (or an explicit BR_SKIP_BUILD=0) overrides this.
#
# BR_SKIP_BUILD=1 is kept as an explicit "verify-only, fail if missing" mode so
# a strict caller can demand reuse.
IMAGES_PRESENT=0
if [ -f "$OUTDIR/vmlinux.hex" ] && [ -f "$OUTDIR/boot_stub.hex" ] \
   && [ -f "$OUTDIR/kernel_entry.offset" ]; then
    IMAGES_PRESENT=1
fi

# Precedence: FORCE_BUILD=1 or an EXPLICIT BR_SKIP_BUILD=0 forces a full
# rebuild; BR_SKIP_BUILD=1 is strict reuse (fail if missing); the default
# (neither set) reuses whatever is present.  The old test
# `[ "${BR_SKIP_BUILD:-0}" = "0" ]` matched the UNSET case too, so plain
# runSoC invocations never reached the reuse branch and always rebuilt.
if [ "${FORCE_BUILD:-0}" = "1" ] || [ "${BR_SKIP_BUILD-}" = "0" ]; then
    : # full rebuild
elif [ "$IMAGES_PRESENT" = "1" ]; then
    if [ "${BR_SKIP_BUILD:-0}" = "1" ]; then
        echo "  BR_SKIP_BUILD=1 and images exist — reusing $OUTDIR"
    else
        echo "  buildroot images already present ($OUTDIR) — reusing (FORCE_BUILD=1 to rebuild)"
    fi
    exit 0
elif [ "${BR_SKIP_BUILD:-0}" = "1" ]; then
    echo "ERROR: BR_SKIP_BUILD=1 but images missing in $OUTDIR" >&2
    exit 1
fi

# 0. Make sure the (cached or fetchable) kernel tarball is available so
#    buildroot never re-downloads it from kernel.org.
if [ ! -f "$KERNEL_TARBALL" ]; then
    echo "  fetching kernel tarball into the shared cache (once)..."
    CACHE_DIR="$CACHE_DIR" "$RICKIII_HOME/bin/fetch_source.bash" "$RICKIII_HOME/verification/soc/software/cases/linux/spec" >/dev/null
fi
[ -f "$KERNEL_TARBALL" ] || { echo "ERROR: kernel tarball missing: $KERNEL_TARBALL" >&2; exit 1; }

# 1. fetch + stage PRISTINE buildroot source (flock-serialized shared
#    cache, per-case /tmp stage — identical method to the linux case).
SRC="$(CACHE_DIR="$CACHE_DIR" STAGE_DIR="$STAGE_DIR" \
       "$RICKIII_HOME/bin/fetch_source.bash" "$CASE_DIR/spec")"
echo "  buildroot source: $SRC"
[ -f "$SRC/Makefile" ] || { echo "ERROR: $SRC has no Makefile" >&2; exit 1; }

# Buildroot's dependencies check rejects a '.' or CWD entry in
# LD_LIBRARY_PATH ("You seem to have the current working directory in your
# LD_LIBRARY_PATH...").  Interactive shells here often carry one — drop it
# so the scripted flow works from any caller environment.
if [ -n "${LD_LIBRARY_PATH:-}" ]; then
    case ":$LD_LIBRARY_PATH:" in
        *::*|*":.:"*|*":$PWD:"*)
            LD_LIBRARY_PATH="$(printf '%s' "$LD_LIBRARY_PATH" | tr ':' '\n' | \
                awk -v pwd="$PWD" 'NF && $0 != "." && $0 != pwd' | paste -sd: -)"
            export LD_LIBRARY_PATH
            echo "  sanitized LD_LIBRARY_PATH (dropped '.'/cwd entries for the buildroot deps check)"
            ;;
    esac
fi

# Buildroot-tree patches: BR2_GLOBAL_PATCH_DIR only covers packages, but the
# arch CPU choices live in buildroot itself — apply them to the staged tree
# here, before the defconfig fixes up the config.
for p in "$EXT_DIR"/buildroot-patches/*.patch; do
    [ -e "$p" ] || continue
    echo "  applying buildroot patch: $(basename "$p")"
    patch -d "$SRC" -p1 < "$p"
done

# Persistent package download cache (BR2_DL_DIR): buildroot honors this env
# var for ALL source downloads, so they survive the per-run /tmp stage trap
# (which deletes $BUILDDIR — and with it the dl dir — at exit) and are shared
# across runs in different locations using the same cache folder.
if [ -z "${BR2_DL_DIR:-}" ]; then
    BR2_DL_DIR="$HOME/.cache/rickiii-br-dl"
    export BR2_DL_DIR
fi
mkdir -p "$BR2_DL_DIR"
echo "  package download cache (BR2_DL_DIR): $BR2_DL_DIR"

# 2. configure + build buildroot (kernel + initramfs rootfs) out-of-tree.
if [ "${BR_PERSIST:-0}" != "1" ]; then
    rm -rf "$BUILDDIR"
fi
KERNEL_TB_ARGS="BR2_LINUX_KERNEL_CUSTOM_TARBALL_LOCATION=file://$KERNEL_TARBALL"

# Rootfs libc: GLIBC ONLY.  musl and uclibc-ng are buggy on MIPS (both were
# tried here and misbehave on this core); their defconfigs have been removed
# so the flow cannot select them.  The embedded initramfs in the cached
# images must be a glibc build (lib/libc.so.6 = "GNU C Library").
BUILDROOT_DEFCONFIG="${BUILDROOT_DEFCONFIG:-rickiii_glibc_defconfig}"
make -C "$SRC" O="$BUILDDIR" \
    BR2_EXTERNAL="$EXT_DIR" \
    "$KERNEL_TB_ARGS" \
    "$BUILDROOT_DEFCONFIG"
echo "  buildroot configured ($BUILDROOT_DEFCONFIG); running full build (-j$BUILD_NJOBS) ..."
make -C "$SRC" O="$BUILDDIR" \
    BR2_EXTERNAL="$EXT_DIR" \
    "$KERNEL_TB_ARGS" \
    -j"$BUILD_NJOBS"

# 3. the built kernel (initramfs embedded)
VMLINUX="$BUILDDIR/images/vmlinux"
[ -f "$VMLINUX" ] || { echo "ERROR: $VMLINUX missing" >&2; exit 1; }

# 4. flat image + boot stub stamping (same recipe as the linux case).
"$TOOLCHAIN/mips-mti-elf-objcopy" -O binary "$VMLINUX" "$OUTDIR/vmlinux.bin"
cp "$BUILDDIR/build/linux-custom/.config" "$OUTDIR/kernel.config" 2>/dev/null || true

ENTRY_VA64=$("$TOOLCHAIN/mips-mti-elf-nm" "$VMLINUX" | awk '/ T kernel_entry$/ {print $1}')
ENTRY_VA32="${ENTRY_VA64:8}"
LOAD_VA32="80100000"
ENTRY_OFF=$((16#$ENTRY_VA32 - 16#$LOAD_VA32))
STUB_ENTRY="$(printf '0xffffffff%08x' $((16#$LOAD_VA32 + $ENTRY_OFF)))"
echo "kernel_entry = $STUB_ENTRY (offset 0x$(printf %x $ENTRY_OFF))"
printf '%x\n' $ENTRY_OFF > "$OUTDIR/kernel_entry.offset"

BOOT_STUB_S="$CASE_DIR/boot_stub.S"
sed "s/0xffffffff808b0338   \/\/ BOOT_STUB_KERNEL_ENTRY/$STUB_ENTRY   \/\/ BOOT_STUB_KERNEL_ENTRY/" \
    "$BOOT_STUB_S" > "$BUILDDIR/boot_stub.S"
grep -q "dli     \$t0, $STUB_ENTRY" "$BUILDDIR/boot_stub.S" || \
    { echo "ERROR: stub entry stamp failed" >&2; exit 1; }

cat > "$BUILDDIR/boot_stub.ld" <<'EOF'
OUTPUT_FORMAT("elf64-tradlittlemips")
ENTRY(_start)
SECTIONS {
    . = 0xffffffffbfc00000;         /* kseg1 alias of PA 0x1FC00000, boot RAM */
    .text : { *(.text) }
    /DISCARD/ : { *(.reginfo) *(.MIPS.abiflags) *(.gnu.attributes) }
}
EOF

"$TOOLCHAIN/mips-mti-elf-gcc" -mips3 -EL -msoft-float -mabi=64 -nostdlib \
    -fno-pic -mno-abicalls -G 0 -c "$BUILDDIR/boot_stub.S" \
    -o "$BUILDDIR/boot_stub.o"
"$TOOLCHAIN/mips-mti-elf-ld" -EL -T "$BUILDDIR/boot_stub.ld" \
    -o "$BUILDDIR/boot_stub.elf" "$BUILDDIR/boot_stub.o"
"$TOOLCHAIN/mips-mti-elf-objcopy" -O binary "$BUILDDIR/boot_stub.elf" \
    "$OUTDIR/boot_stub.bin"

# 5. Convert both to $readmemh hex
"$RICKIII_HOME/bin/bin2hex.py" "$OUTDIR/boot_stub.bin"               # offset 0 = PA 0x1FC00000
"$RICKIII_HOME/bin/bin2hex.py" -o 0x00100000 "$OUTDIR/vmlinux.bin"   # offset = PA 0x00100000

echo "== buildroot images ready in $OUTDIR =="
