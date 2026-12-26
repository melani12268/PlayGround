#!/usr/bin/env bash
set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CAPTURE_URL="${CAPTURE_URL:-}"
CAPTURE_DIR="${CAPTURE_DIR:-}"
RUNTIME_DIR="${RUNTIME_DIR:-/home/runner/work/_temp/omgithub-runtime}"

run() {
  /usr/bin/time -p "$@"
}

[[ -n "$CAPTURE_URL" ]] || { echo "CAPTURE_URL is required." >&2; exit 1; }
[[ -n "$CAPTURE_DIR" ]] || { echo "CAPTURE_DIR is required." >&2; exit 1; }
case "$CAPTURE_DIR/" in
  "$PROJECT_DIR/"*) echo "Capture evidence must be outside the project directory." >&2; exit 1 ;;
esac

export CAPTURE_URL CAPTURE_DIR RUNTIME_DIR
run mkdir -p "$CAPTURE_DIR" || exit 1
set +e
run node "$RUNTIME_DIR/scripts/default-capture.mjs"
status=$?
set -e
exit "$status"
