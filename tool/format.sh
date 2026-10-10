#!/usr/bin/env bash
# 统一格式化。与 CI 保持一致。
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$ROOT_DIR/tool/_sdk.sh"
cd "$ROOT_DIR"

echo "[format] dart format lib test integration_test tool"
"${DART_CMD[@]}" format --output=none --set-exit-if-changed lib test integration_test tool
