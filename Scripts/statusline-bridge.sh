#!/bin/sh
# Antigravity Monitor - Official CLI statusLine JSON Bridge
# Receives official Antigravity CLI session & quota JSON via stdin
# and atomically writes it with owner-only permissions (0600).

umask 077

CACHE_DIR="$HOME/Library/Application Support/AntigravityMonitor"
mkdir -p "$CACHE_DIR" 2>/dev/null || exit 0
chmod 700 "$CACHE_DIR" 2>/dev/null || true

TMP_FILE="$(mktemp "$CACHE_DIR/cli_status.json.XXXXXX" 2>/dev/null)" || exit 0
if cat > "$TMP_FILE" 2>/dev/null; then
    if [ -s "$TMP_FILE" ]; then
        chmod 600 "$TMP_FILE" 2>/dev/null || true
        mv -f "$TMP_FILE" "$CACHE_DIR/cli_status.json" 2>/dev/null || rm -f "$TMP_FILE" 2>/dev/null
    else
        rm -f "$TMP_FILE" 2>/dev/null
    fi
else
    rm -f "$TMP_FILE" 2>/dev/null
fi

exit 0
