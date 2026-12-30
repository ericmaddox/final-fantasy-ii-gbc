#!/usr/bin/env bash
set -euo pipefail

# Clean-clone source-only build verification script.
# Usage: bash tools/verify_clean_clone.sh <path-to-pinned-nes-rom> [expected-gbc-crc32]
# Clones the current repo HEAD into a fresh temp directory, checks zero forbidden binaries
# are tracked, places the pinned NES ROM (verifying PRG CRC32 42095C30), runs `make`,
# and compares the built build/ff2gbc.gbc CRC32 against expected-gbc-crc32 (if given).

NES_SRC="${1:-}"
EXPECTED_CRC="${2:-}"
EXPECTED_ROM_NAME="Final Fantasy II (English v2.2b)[Restored v1.0d].nes"

if [[ -z "$NES_SRC" || ! -f "$NES_SRC" ]]; then
  echo "Usage: $0 <path-to-pinned-nes-rom> [expected-gbc-crc32]" >&2
  exit 2
fi

REPO_ROOT="$(git rev-parse --show-toplevel)"
COMMIT_SHA="$(git rev-parse HEAD)"
TMP_CLONE="$(mktemp -d /tmp/ff2gbc_clean_XXXXXX)"
trap 'rm -rf "$TMP_CLONE"' EXIT

echo "Cloning $REPO_ROOT at $COMMIT_SHA into $TMP_CLONE..."
git clone --quiet "$REPO_ROOT" "$TMP_CLONE"
git -C "$TMP_CLONE" checkout --quiet "$COMMIT_SHA"

# Verify zero forbidden binary artifacts are tracked in git
FORBIDDEN="$(git -C "$TMP_CLONE" ls-files | grep -E '\.(nes|gbc|gb|wav|bps)$|^build/' || true)"
if [[ -n "$FORBIDDEN" ]]; then
  echo "FAIL: Tracked forbidden artifacts found:" >&2
  echo "$FORBIDDEN" >&2
  exit 1
fi
echo "PASS: Source-only check (zero tracked .nes/.gbc/.gb/.wav/.bps/build/ files)"

cp "$NES_SRC" "$TMP_CLONE/$EXPECTED_ROM_NAME"
PRG_CRC="$(python3 -c 'import sys, zlib; d=open(sys.argv[1],"rb").read(); print(f"{zlib.crc32(d[16:]) & 0xFFFFFFFF:08X}")' "$TMP_CLONE/$EXPECTED_ROM_NAME")"
if [[ "$PRG_CRC" != "42095C30" ]]; then
  echo "FAIL: NES PRG CRC32 mismatch: got $PRG_CRC, expected 42095C30" >&2
  exit 1
fi
echo "PASS: Pinned NES ROM PRG CRC32 = $PRG_CRC"

make -C "$TMP_CLONE" -s all
BUILT_ROM="$TMP_CLONE/build/ff2gbc.gbc"
BUILT_SIZE="$(wc -c < "$BUILT_ROM" | tr -d ' ')"
BUILT_CRC="$(python3 -c 'import sys, zlib; d=open(sys.argv[1],"rb").read(); print(f"{zlib.crc32(d) & 0xFFFFFFFF:08X}")' "$BUILT_ROM")"
echo "Clean-clone build complete: build/ff2gbc.gbc size=${BUILT_SIZE} bytes CRC32=${BUILT_CRC}"

if [[ -n "$EXPECTED_CRC" && "${BUILT_CRC^^}" != "${EXPECTED_CRC^^}" ]]; then
  echo "FAIL: Clean-clone ROM CRC32 mismatch: got $BUILT_CRC, expected $EXPECTED_CRC" >&2
  exit 1
fi
echo "PASS: Clean-clone source-only build matches expected CRC32!"
