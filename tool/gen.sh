#!/usr/bin/env bash
# 一键生成：slang 翻译 + build_runner。
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$ROOT_DIR/tool/_sdk.sh"
cd "$ROOT_DIR"

echo "[gen] slang"
"${DART_CMD[@]}" run slang

echo "[gen] build_runner build"
"${DART_CMD[@]}" run build_runner build
