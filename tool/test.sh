#!/usr/bin/env bash
# 本地完整测试流水线：analyze + test（-r compact）。
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$ROOT_DIR/tool/_sdk.sh"
cd "$ROOT_DIR"

echo "[test] flutter analyze"
"${FLUTTER_CMD[@]}" analyze

echo "[test] flutter test"
"${FLUTTER_CMD[@]}" test -r compact "$@"
