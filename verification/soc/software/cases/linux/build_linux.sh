#!/usr/bin/env bash
# soc/software/cases/linux/build_linux.sh — build the Rick-III Linux kernel
#                                   + boot stub, out-of-tree, parallel-safe.
#
# Source flow (spec + shared cache + per-case /tmp stage — modeled on the
# fpga project's sw/linux/build_linux.sh):
#   1. bin/fetch_source.bash (COMMON fetcher, RICKIII_HOME/bin on PATH)
#      downloads/verifies the release tarball described by ./spec into a
#      SHARED cache ($CACHE_DIR, flock-serialized so concurrent fetches
#      from linux + linux+32 / SLURM nodes cannot corrupt it) and stages a
#      PRISTINE copy in a PER-CASE /tmp dir ($STAGE_DIR).
#   2. applies patches/*.patch + copies the case defconfig into the staged
#      copy (forward/fuzz, idempotent).  The shared kernel is NEVER patched
#      in place, so two cases using the same source no longer conflict.
#   3. configures + builds OUT-OF-TREE in $BUILDDIR (never $SRC).
#   4. stamps the boot stub with the kernel entry + hexifies both images:
#        boot_stub.hex  -> boot RAM (PA 0x1FC00000, MEM_INIT_FILE)
#        vmlinux.hex    -> main RAM   (PA 0x00100000, MEM_INIT_FILE2)
#
#   /tmp is PURE SCRATCH: $STAGE_DIR and $BUILDDIR default under
#   /tmp/rickiii-soc/<case>/, are recreated on every run, and are cleaned
#   up when the run ends (trap EXIT).  Only the final images land in
#   $OUTDIR — the project folder.
#
# Outputs (into $OUTDIR):
#   vmlinux.bin        flat kernel image (load at PA 0x00100000, MEM_INIT_FILE2)
#   boot_stub.bin      boot stub (load at boot RAM PA 0x1FC00000, MEM_INIT_FILE)
#   boot_stub.hex, vmlinux.hex  $readmemh-ready images
#   kernel_entry.offset  the entry offset stamped into boot_stub
#
# Usage:
#   build_linux.sh [OUTDIR] [RICKIII_HOME]
# Env:
#   BUILDDIR        out-of-tree kbuild scratch (default /tmp/rickiii-soc/<case>/build)
#   DEFCONFIG_NAME  rickiii_fpu_defconfig (default) | rickiii_generic_defconfig
#   CACHE_DIR       shared source cache (default $RICKIII_HOME/.cache)
#   STAGE_DIR       pristine source scratch (default /tmp/rickiii-soc/<case>/stage)
#   TOOLCHAIN / BUILD_NJOBS
set -euo pipefail

OUTDIR="${1:-$(pwd)/out}"
RICKIII_HOME="${2:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)}"
CASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CASE_NAME="$(basename "$CASE_DIR")"
SOFT_DIR="$(cd "$CASE_DIR/.." && pwd)"

CACHE_DIR="${CACHE_DIR:-"$RICKIII_HOME/.cache"}"
# /tmp is PURE scratch: source stage and out-of-tree build are recreated on
# every run and cleaned up when the run ends; only the final hex/bin images
# are copied back to $OUTDIR (the project folder).  The scratch root is
# unique PER INVOCATION (<case>-<epoch>-<pid>-<rand>) so concurrent runs of
# the same case never share a /tmp build folder.
SCRATCH="${TMPDIR:-/tmp}/rickiii-soc/${CASE_NAME}-$(date +%s)-$$-$RANDOM"
STAGE_DIR="${STAGE_DIR:-"$SCRATCH/stage"}"
BUILDDIR="${BUILDDIR:-"$SCRATCH/build"}"
cleanup() { rm -rf "$STAGE_DIR" "$BUILDDIR"; }
trap cleanup EXIT
DEFCONFIG_NAME="${DEFCONFIG_NAME:-rickiii_fpu_defconfig}"
DEFCONFIG="$CASE_DIR/$DEFCONFIG_NAME"
BOOT_STUB_S="$CASE_DIR/boot_stub.S"
BUILD_NJOBS="${BUILD_NJOBS:-$(nproc)}"
TOOLCHAIN="${TOOLCHAIN:-/hs_storage0/tools/toolchains/cip/20241220/bin}"
export PATH="$TOOLCHAIN:$PATH"

echo "== Rick-III Linux build ($CASE_NAME) =="
echo "  source cache: $CACHE_DIR"
echo "  source stage: $STAGE_DIR"
echo "  build:        $BUILDDIR"
echo "  out:          $OUTDIR"
mkdir -p "$OUTDIR"

# 1. fetch + stage pristine kernel source (flock-serialized fetch into the
#    shared cache, per-case stage under /tmp)
SRC="$(CACHE_DIR="$CACHE_DIR" STAGE_DIR="$STAGE_DIR" \
       "$RICKIII_HOME/bin/fetch_source.bash" "$CASE_DIR/spec")"
echo "  source: $SRC"
[ -f "$SRC/Makefile" ] || { echo "ERROR: $SRC has no Makefile" >&2; exit 1; }

# 2. Apply the machine patch to the STAGED copy.  fetch_source.bash always
#    delivers a PRISTINE stage (tarball re-extracted / git reset on every
#    fetch), so a plain forward/fuzz apply is deterministic and never needs
#    undo bookkeeping.
for p in "$CASE_DIR"/patches/*.patch; do
    [ -e "$p" ] || continue
    echo "  applying $p"
    (cd "$SRC" && patch -p1 --batch --fuzz=4 --forward < "$p") || \
        { echo "ERROR: patch $p did not apply to $SRC" >&2; exit 1; }
done
cp "$DEFCONFIG" "$SRC/arch/mips/configs/rickiii_generic_defconfig"

# 3. configure + build out-of-tree (BUILDDIR is per-case via runSoC)
rm -rf "$BUILDDIR"
make -C "$SRC" ARCH=mips CROSS_COMPILE=mips-mti-elf- O="$BUILDDIR" \
    rickiii_generic_defconfig
make -C "$SRC" ARCH=mips CROSS_COMPILE=mips-mti-elf- O="$BUILDDIR" \
    -j"$BUILD_NJOBS" vmlinux

# 4. flat image + boot stub stamping
"$TOOLCHAIN/mips-mti-elf-objcopy" -O binary "$BUILDDIR/vmlinux" "$OUTDIR/vmlinux.bin"
cp "$BUILDDIR/.config" "$OUTDIR/kernel.config"

# nm prints the full 64-bit VA (ffffffff808b0e78); we only need the low
# 32 bits (the upper 32 are always 0xffffffff in the kseg maps).
ENTRY_VA64=$("$TOOLCHAIN/mips-mti-elf-nm" "$BUILDDIR/vmlinux" | awk '/ T kernel_entry$/ {print $1}')
ENTRY_VA32="${ENTRY_VA64:8}"
LOAD_VA32="80100000"                 # low 32 bits of load-$(CONFIG_MACH_RICKIII)
ENTRY_OFF=$((16#$ENTRY_VA32 - 16#$LOAD_VA32))
STUB_ENTRY="$(printf '0xffffffff%08x' $((16#$LOAD_VA32 + $ENTRY_OFF)))"
echo "kernel_entry = $STUB_ENTRY (offset 0x$(printf %x $ENTRY_OFF))"
printf '%x\n' $ENTRY_OFF > "$OUTDIR/kernel_entry.offset"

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
"$RICKIII_HOME/bin/bin2hex.py" "$OUTDIR/boot_stub.bin"              # boot_stub.hex  (offset 0 = PA 0x1FC00000)
"$RICKIII_HOME/bin/bin2hex.py" -o 0x00100000 "$OUTDIR/vmlinux.bin"  # vmlinux.hex    (offset = PA 0x00100000)

echo "== boot stub disassembly (first lines) =="
"$TOOLCHAIN/mips-mti-elf-objdump" -d "$BUILDDIR/boot_stub.elf" | head -20
echo "== done =="
echo "  boot_stub.hex (boot RAM @ MEM_INIT_FILE)"
echo "  vmlinux.hex   (main RAM @ MEM_INIT_FILE2, PA 0x00100000)"
