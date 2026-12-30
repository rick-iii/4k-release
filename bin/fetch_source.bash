#!/usr/bin/env bash
# ============================================================================
# fetch_source.bash — common source fetcher for Rick-III SoC software cases
# (linux, linux+32, coremark, dhrystone, ...) and any other spec-based
# third-party source.  Parallel-safe: shared cache + per-build /tmp stage.
#
#   Usage:
#     fetch_source.bash <SPEC>
#
#   A spec file is one var per line (blank lines and # comments ignored):
#     VER=7.1.7                          # human-readable version (informational)
#     SRCS="tbl::<tarball-url>"          # download a release tarball  [linux]
#     SRCS="git::commit=<sha>::<url>"    # clone repo, checkout the pinned commit
#     SRCS="git::<url>"                  # clone repo, checkout origin/HEAD
#     CHKSUMS="sha256::<hex>"            # required for tbl::; verified
#
#   Behaviour:
#     * EVERYTHING under the cache (and the per-package stage) runs under an
#       exclusive flock on $CACHE_DIR/.fetch.lock, so two cases — or two
#       SLURM nodes sharing the filesystem — fetching the SAME source
#       concurrently serialize instead of corrupting the cache.
#     * tarballs cache under <cache>/; a cached file whose sha256 matches
#       CHKSUMS is reused with NO network traffic, otherwise it is
#       re-downloaded to a temp name that only enters the cache after the
#       checksum verifies.  The tarball is re-extracted FRESH into
#       <stage>/<name> on every call — a tbl:: stage is ALWAYS pristine, so
#       build scripts may patch it freely and never need to undo that; the
#       next fetch restores.  (No git history in a tarball = the cheap,
#       deterministic path for big repos like linux; re-runs stay simple.)
#     * git sources cache as a bare mirror <cache>/<name>.git and are
#       checked out into a pristine work copy at <stage>/<name>.  A pinned
#       commit already reachable in the mirror is served fully offline; the
#       mirror is brought up from origin only when the pin is missing.  The
#       staged work copy is ALWAYS force-reset to the pinned commit (build
#       scripts may patch it freely; re-fetch simply restores).
#     * the staged pristine source dir is printed on stdout — build scripts
#       touch ONLY the staged copy, never the cache.
#
#   Env overrides:
#     CACHE_DIR    cache location   (default "$RICKIII_HOME/.cache", shared fs)
#     STAGE_DIR    source staging   (default ${TMPDIR:-/tmp}/rickiii-<proj>/<pkg>)
#     TMPDIR       temp root for the default STAGE_DIR
#
#   Example (linux case; RICKIII_HOME/bin on PATH via source_env.bash):
#     STAGE_DIR=/tmp/rickiii-soc/linux-kernel fetch_source.bash \
#       $RICKIII_HOME/verification/soc/software/cases/linux/spec
#     => /tmp/rickiii-soc/linux-kernel/linux-7.1.7
# ============================================================================
set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: fetch_source.bash <spec-file>" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RICKIII_HOME="$(cd "$SCRIPT_DIR/.." && pwd)"

SPEC="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
[ -f "$SPEC" ] || { echo "ERROR: spec not found: $SPEC" >&2; exit 1; }

PKG="$(basename "$(dirname "$SPEC")")"          # e.g. "linux", "linux+32", "coremark"
PROJECT="$(basename "$RICKIII_HOME")"           # e.g. "rick-iii"

CACHE_DIR="${CACHE_DIR:-"$RICKIII_HOME/.cache"}"
DEFAULT_STAGE="${TMPDIR:-/tmp}/rickiii-$PROJECT/$PKG"
STAGE_DIR="${STAGE_DIR:-"$DEFAULT_STAGE"}"

# ---- parse the spec ---------------------------------------------------------
VER=""; SRCS=""; CHKSUMS=""
while IFS= read -r line || [ -n "$line" ]; do
    [ -z "$line" ] && continue
    [[ "$line" =~ ^# ]] && continue
    case "$line" in
        VER=*)     VER="${line#VER=}" ;;
        SRCS=*)    SRCS="${line#SRCS=}" ;;
        CHKSUMS=*) CHKSUMS="${line#CHKSUMS=}" ;;
    esac
done < "$SPEC"

# expand bash parameter references the spec may use (e.g. ${VER%%.*})
eval "SRCS=$SRCS"        # SRCS="tbl::...${VER%%.*}..." -> literal URL
[ -n "$SRCS" ] || { echo "ERROR: no SRCS in $SPEC" >&2; exit 1; }
[ -n "$CHKSUMS" ] && eval "CHKSUMS=$CHKSUMS"

mkdir -p "$CACHE_DIR" "$STAGE_DIR"

# ---- serialize cache+stage under one exclusive flock ------------------------
# Two cases / nodes fetching the SAME source concurrently would both write
# the cache (mirror clone, tarball download, extraction).  flock makes the
# loser wait for the winner; the winner publishes a complete, checksummed
# artifact before releasing the lock.
LOCK="$CACHE_DIR/.fetch.lock"
exec 9>"$LOCK"
if ! flock -x -w 1800 9; then
    echo "ERROR: could not lock $LOCK (another fetch holds it >30 min)" >&2
    exit 1
fi
trap 'flock -u 9' EXIT

echo "== fetch_source: $PKG (VER=$VER) ==" >&2
echo "  spec:  $SPEC" >&2
echo "  srcs:  $SRCS" >&2
echo "  cache: $CACHE_DIR" >&2
echo "  stage: $STAGE_DIR" >&2

# ---- helpers ----------------------------------------------------------------
sha256_of() { echo "${CHKSUMS#sha256::}"; }

check_sha() {   # check_sha FILE [expected]  -> 0 ok, 1 mismatch
    local f="$1" exp="$2"
    [ -f "$f" ] || return 1
    local got; got="$(sha256sum "$f" | awk '{print $1}')"
    [ "$got" = "$exp" ]
}

# ---- tarball source ---------------------------------------------------------
fetch_tbl() {
    local url="$1" fname expected got
    fname="$(basename "$url")"
    expected="$(sha256_of)"
    [ -n "$expected" ] || { echo "ERROR: tbl:: source requires CHKSUMS" >&2; exit 1; }
    local cached="$CACHE_DIR/$fname"

    if check_sha "$cached" "$expected"; then
        echo "  cache HIT  : $fname (sha256 ok)" >&2
    else
        echo "  cache MISS : $fname — downloading" >&2
        local tmp="$CACHE_DIR/.$fname.download.$$"
        rm -f "$tmp"
        curl -fL --retry 3 -o "$tmp" "$url"
        got="$(sha256sum "$tmp" | awk '{print $1}')"
        echo "  sha256($fname) = $got" >&2
        if [ "$got" != "$expected" ]; then
            rm -f "$tmp"
            echo "ERROR: checksum mismatch (expected $expected)" >&2
            exit 1
        fi
        mv "$tmp" "$cached"
        echo "  cached:  $cached" >&2
    fi

    local name="${fname%.tar.xz}"; name="${name%.tar.bz2}"
    name="${name%.tar.gz}"; name="${name%.tgz}"; name="${name%.tar}"
    local src="$STAGE_DIR/$name"
    # Always re-extract fresh: a tarball stage must be pristine for the
    # build script to patch deterministically, and re-runs (which leave a
    # previously patched copy behind) must not need undo bookkeeping.
    rm -rf "$src"
    echo "  extracting to $src" >&2
    local xtmp="$STAGE_DIR/.$name.$$"
    rm -rf "$xtmp"; mkdir -p "$xtmp"
    case "$fname" in
        *.tar.xz)   tar -xJf "$cached" -C "$xtmp" ;;
        *.tar.bz2)  tar -xjf "$cached" -C "$xtmp" ;;
        *.tar.gz|*.tgz) tar -xzf "$cached" -C "$xtmp" ;;
        *.tar)      tar -xf  "$cached" -C "$xtmp" ;;
        *)          echo "ERROR: unknown archive type: $fname" >&2; exit 1 ;;
    esac
    local inner
    inner="$(find "$xtmp" -mindepth 1 -maxdepth 1 -type d | head -1)"
    [ -n "$inner" ] && mv "$inner" "$src" && rm -rf "$xtmp"
    [ -d "$src" ]  || { echo "ERROR: extract produced no source dir" >&2; exit 1; }
    echo "$src"
}

# ---- git source -------------------------------------------------------------
fetch_git() {
    # SRCS="git::commit=<sha_or_ref>::<url>"  or  SRCS="git::<url>"
    local rest="${SRCS#git::}" commit="" url="$rest"
    if [[ "$rest" =~ ^commit=([^:]+)::(.*)$ ]]; then
        commit="${BASH_REMATCH[1]}"; url="${BASH_REMATCH[2]}"
    fi
    # name = repo basename without scheme/query (e.g. "coremark"), never the
    # URL scheme (an earlier draft: basename "${url%%:*}" -> "https")
    local name
    name="$(basename "${url%%\?*}" .git)"
    name="${name%/}"
    [ -n "$name" ] || name="src"
    local mirror="$CACHE_DIR/$name.git"
    local src="$STAGE_DIR/$name"

    if [ ! -d "$mirror" ]; then
        echo "  cloning $url -> $mirror"
        git clone --mirror "$url" "$mirror"
    else
        echo "  mirror HIT: $mirror" >&2
    fi

    if [ -z "$commit" ]; then
        commit="$(git -C "$mirror" for-each-ref --format='%(refname:short)' \
                  refs/remotes/origin/HEAD 2>/dev/null | sed 's#origin/##')"
        [ -n "$commit" ] || commit=master
    fi

    # Fetch the pin into the mirror only when it is missing (a seeded mirror
    # that already holds the pin stays fully offline; otherwise origin is
    # brought up so the wanted commit becomes reachable).
    want_sha="$(git -C "$mirror" rev-parse --verify --quiet "$commit^{commit}")"
    if [ -z "$want_sha" ] && [ "$(git -C "$mirror" cat-file -t "$commit" 2>/dev/null)" != "commit" ]; then
        echo "  pin $commit not in mirror — fetching from origin" >&2
        git -C "$mirror" fetch --prune --tags origin || \
            { echo "ERROR: cannot fetch $commit from origin" >&2; exit 1; }
        want_sha="$(git -C "$mirror" rev-parse --verify --quiet "$commit^{commit}")"
        [ -n "$want_sha" ] || { echo "ERROR: $commit not found after fetch" >&2; exit 1; }
    fi
    [ -n "$want_sha" ] || want_sha="$commit"

    if [ ! -d "$src" ]; then
        echo "  cloning work copy $src" >&2
        git clone -q "$mirror" "$src"
    fi
    # Make the stage pristine at the pin: prior builds may have applied
    # patches into this work copy; headers/refs also drift on re-runs.
    git -C "$src" reset -q --hard "$want_sha" 2>/dev/null || \
        git -C "$src" checkout -q -f "$want_sha"
    git -C "$src" clean -q -fdx
    local have; have="$(git -C "$src" rev-parse HEAD)"
    [ "$have" = "$want_sha" ] || { echo "ERROR: stage HEAD $have != wanted $want_sha" >&2; exit 1; }
    echo "  SRC: $src @ $(git -C "$src" rev-parse --short HEAD)" >&2
    echo "$src"
}

case "$SRCS" in
    tbl::*)  fetch_tbl "${SRCS#tbl::}" ;;
    git::*)  fetch_git ;;
    *)       echo "ERROR: unsupported SRCS scheme: $SRCS" >&2; exit 1 ;;
esac
