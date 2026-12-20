#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
FUGAZI_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE="$(cd "$FUGAZI_DIR/.." && pwd)"   # siblings: Fugazi, Catastrophe, Jawaka
PLATFORM="${PLATFORM:-mlp1}"
CATASTROPHE_DIR="${CATASTROPHE_DIR:-$WORKSPACE/Catastrophe}"
CATASTROPHE_ABS="$(cd "$CATASTROPHE_DIR" && pwd)"
IMAGE="${MLP1_TOOLCHAIN_IMAGE:-ghcr.io/utility-muffin-research-kitchen/xylem-toolchain:local}"
echo "=== Building Fugazi for $PLATFORM (Catastrophe: $CATASTROPHE_ABS) ==="
docker run --rm \
	-e MLP1_BUILD_PROFILE="${MLP1_BUILD_PROFILE:-release}" \
	-e PLATFORM="$PLATFORM" \
	-v "$FUGAZI_DIR":/workspace/Fugazi \
	-v "$CATASTROPHE_ABS":/workspace/Catastrophe:ro \
	-w /workspace/Fugazi \
	"$IMAGE" \
	make -C ports/mlp1 PLATFORM="$PLATFORM" CATA="/workspace/Catastrophe"
if [ "$PLATFORM" = "rgdsplus" ]; then
	echo "=== Build complete: build/rgdsplus/bin/fugazi ==="
else
	echo "=== Build complete: ports/mlp1/pak/bin/fugazi ==="
fi
