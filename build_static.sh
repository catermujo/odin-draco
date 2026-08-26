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
    Darwin:arm64) ARCH_DIR="darwin_arm64"; LIB_EXT="darwin"; CPU="$(sysctl -n hw.ncpu)" ;;
    Darwin:x86_64) ARCH_DIR="darwin_x64"; LIB_EXT="darwin"; CPU="$(sysctl -n hw.ncpu)" ;;
    Linux:aarch64|Linux:arm64) ARCH_DIR="linux_arm64"; LIB_EXT="linux"; CPU="$(nproc)" ;;
    Linux:amd64|Linux:x86_64) ARCH_DIR="linux_x64"; LIB_EXT="linux"; CPU="$(nproc)" ;;
    *) echo "unsupported Draco build host: $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac

BUILD_DIR="$BASE/build_static_$ARCH_DIR"
OUTPUT_DIR="$BASE/$ARCH_DIR"
CORE_LIB="$BUILD_DIR/draco/libdraco.a"
C_API_LIB="$BUILD_DIR/libdraco_c.a"
OUTPUT="$OUTPUT_DIR/draco_c.$LIB_EXT.a"

echo "Configuring static Draco C API..."
cmake -S "$BASE" -B "$BUILD_DIR" \
    -DCMAKE_BUILD_TYPE=Release \
    -DDRACO_C_SHARED=OFF

echo "Building static Draco C API..."
cmake --build "$BUILD_DIR" --target draco_c --config Release -j"$CPU"

test -f "$C_API_LIB"
test -f "$CORE_LIB"
mkdir -p "$OUTPUT_DIR"
rm -f "$OUTPUT"
if [ "$(uname -s)" = "Darwin" ]; then
    libtool -static -o "$OUTPUT" "$C_API_LIB" "$CORE_LIB"
else
    ar -M <<EOF
create $OUTPUT
addlib $C_API_LIB
addlib $CORE_LIB
save
end
EOF
    ranlib "$OUTPUT"
fi

echo "Static Draco build completed successfully!"
