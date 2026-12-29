#!/usr/bin/env bash
set -euo pipefail
GAME="${1:-bomberman}"
AGENT="${2:-dsh-tui}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LOVE_BIN="${LOVE_BIN:-$(command -v love || echo /Applications/love.app/Contents/MacOS/love)}"
TARGET="$REPO_ROOT/submissions/$GAME/$AGENT"
if [ ! -d "$TARGET" ]; then
  echo "Usage: ./scripts/play.sh <bomberman|flappy|snake|breakout|tetris|tank-low|tank-high> <dsh-tui|droid|omp|claude|opencode>" >&2
  echo "Override LOVE executable path via LOVE_BIN=/path/to/love" >&2
  exit 1
fi
exec "$LOVE_BIN" "$TARGET"
