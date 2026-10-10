#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$ROOT_DIR/tool/_sdk.sh"
cd "$ROOT_DIR"
CONFIG=()
if [[ -f env/prod.json ]]; then CONFIG+=(--dart-define-from-file=env/prod.json); fi
"${DART_CMD[@]}" tool/validate_prod.dart ${CONFIG[@]+"${CONFIG[@]}"} "$@"
exec "${FLUTTER_CMD[@]}" run -t lib/main_prod.dart --flavor prod --release ${CONFIG[@]+"${CONFIG[@]}"} "$@"
