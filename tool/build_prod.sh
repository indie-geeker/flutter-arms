#!/usr/bin/env bash
# Compile validation is explicit. No artifacts are uploaded or distributed.
set -euo pipefail
ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$ROOT_DIR/tool/_sdk.sh"
cd "$ROOT_DIR"
COMPILE_ONLY=false
if [[ "${1:-}" == --compile-only ]]; then COMPILE_ONLY=true; shift; fi
TARGET="${1:-}"
case "$TARGET" in apk|appbundle|web|macos|ios) shift ;; *) echo 'Usage: tool/build_prod.sh [--compile-only] apk|appbundle|web|macos|ios [dart defines]' >&2; exit 1 ;; esac
CONFIG=()
if [[ -f env/prod.json ]]; then CONFIG+=(--dart-define-from-file=env/prod.json); fi
"${DART_CMD[@]}" tool/validate_prod.dart ${CONFIG[@]+"${CONFIG[@]}"} "$@"
if [[ "$COMPILE_ONLY" == false && "$TARGET" != web ]]; then
  if [[ "$TARGET" == apk || "$TARGET" == appbundle ]]; then
    test -f android/key.properties || { echo '[build] Real Android signing configuration required; use --compile-only for unsigned validation.' >&2; exit 1; }
  else
    echo '[build] Apple distribution requires an archive/export with your certificate. Use --compile-only here and follow docs/RELEASE_CHECKLIST.md.' >&2
    exit 1
  fi
fi
ARGS=(build "$TARGET" --release -t lib/main_prod.dart)
if [[ "$TARGET" != web ]]; then ARGS+=(--flavor prod); fi
if [[ "$TARGET" == ios ]]; then ARGS+=(--no-codesign); fi
if [[ "$TARGET" == macos && "$COMPILE_ONLY" == true ]]; then
  "${FLUTTER_CMD[@]}" "${ARGS[@]}" --config-only ${CONFIG[@]+"${CONFIG[@]}"} "$@"
  xcodebuild -workspace macos/Runner.xcworkspace -scheme prod \
    -configuration Release-prod -derivedDataPath build/macos-compile \
    CODE_SIGNING_ALLOWED=NO build
else
  "${FLUTTER_CMD[@]}" "${ARGS[@]}" ${CONFIG[@]+"${CONFIG[@]}"} "$@"
fi
if [[ "$COMPILE_ONLY" == true ]]; then
  echo '[build] Compilation completed. Signing, device behavior, backend and distribution are NOT verified.'
else
  echo '[build] Build completed. Inspect the signing identity before distribution; see docs/RELEASE_CHECKLIST.md.'
fi
