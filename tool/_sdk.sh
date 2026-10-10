#!/usr/bin/env bash
# Shared SDK resolver for Bash shortcuts. This file is sourced by tool/*.sh.

if [[ -z "${ROOT_DIR:-}" ]]; then
  echo "[sdk] ROOT_DIR must be set before sourcing tool/_sdk.sh." >&2
  return 1
fi

if [[ -n "${PROJECT_FLUTTER_BIN:-}" ]]; then
  FLUTTER_CMD=("$PROJECT_FLUTTER_BIN")
  if [[ -n "${PROJECT_DART_BIN:-}" ]]; then
    DART_CMD=("$PROJECT_DART_BIN")
  else
    DART_CMD=("$(dirname "$PROJECT_FLUTTER_BIN")/dart")
  fi
elif [[ -n "${PROJECT_DART_BIN:-}" ]]; then
  FLUTTER_CMD=(flutter)
  DART_CMD=("$PROJECT_DART_BIN")
elif [[ -f "$ROOT_DIR/.fvmrc" ]] && command -v fvm >/dev/null 2>&1; then
  FLUTTER_CMD=(fvm flutter)
  DART_CMD=(fvm dart)
else
  FLUTTER_CMD=(flutter)
  DART_CMD=(dart)
fi
