#!/bin/bash
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)" || exit 1
source "$SCRIPT_DIR/homebrew.sh"
kclip_terminal_action update
