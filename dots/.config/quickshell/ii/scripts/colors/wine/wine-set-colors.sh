#!/usr/bin/env bash
REG_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/user/generated/wine/colors.reg"
WINE_PREFIX_DIR="${WINEPREFIX:-$HOME/.wine}"

command -v wine >/dev/null || exit 0
[[ -f "$REG_FILE" && -f "$WINE_PREFIX_DIR/user.reg" ]] || exit 0

WINEPREFIX="$WINE_PREFIX_DIR" WINEDEBUG=-all wine regedit /S "$REG_FILE"
