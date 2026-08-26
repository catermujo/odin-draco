#!/usr/bin/env bash

set -euo pipefail

BASE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_DIR="$BASE/draco"
REMOTE="https://github.com/google/draco.git"
REVISION=052a31124c75e64dfbf4f9bc0df066e626aeef41

if [ ! -d "$SOURCE_DIR/.git" ]; then
    if [ -e "$SOURCE_DIR" ]; then
        echo "source path exists but is not a git checkout: $SOURCE_DIR" >&2
        exit 1
    fi
    git clone --depth=1 --no-tags "$REMOTE" "$SOURCE_DIR"
    if ! git -C "$SOURCE_DIR" checkout --detach "$REVISION"; then
        git -C "$SOURCE_DIR" fetch origin "$REVISION"
        git -C "$SOURCE_DIR" checkout --detach FETCH_HEAD
    fi
fi

case "$(uname -s):$(uname -m)" in
    Darwin:arm64) ARCH_DIR="darwin_arm64"; SHARED_EXT="dylib"; CPU="$(sysctl -n hw.ncpu)" ;;
    Darwin:x86_64) ARCH_DIR="darwin_x64"; SHARED_EXT="dylib"; CPU="$(sysctl -n hw.ncpu)" ;;
    Linux:aarch64|Linux:arm64) ARCH_DIR="linux_arm64"; SHARED_EXT="so"; CPU="$(nproc)" ;;
    Linux:amd64|Linux:x86_64) ARCH_DIR="linux_x64"; SHARED_EXT="so"; CPU="$(nproc)" ;;
    *) echo "unsupported Draco build host: $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac

BUILD_DIR="$BASE/build_shared_$ARCH_DIR"
OUTPUT_DIR="$BASE/$ARCH_DIR"

echo "Configuring shared Draco C API..."
cmake -S "$BASE" -B "$BUILD_DIR" \
    -DCMAKE_BUILD_TYPE=Release \
    -DDRACO_C_SHARED=ON

echo "Building shared Draco C API..."
cmake --build "$BUILD_DIR" --target draco_c --config Release -j"$CPU"

mkdir -p "$OUTPUT_DIR"
cp "$BUILD_DIR/libdraco_c.$SHARED_EXT" "$OUTPUT_DIR/libdraco_c.$SHARED_EXT"

echo "Shared Draco build completed successfully!"
