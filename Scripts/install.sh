#!/bin/sh
set -eu

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CLI_DIR="$HOME/.gemini/antigravity-cli"
BRIDGE_DST="$CLI_DIR/statusline-bridge.sh"
SETTINGS_FILE="$CLI_DIR/settings.json"

echo "==> 1/3 Installing official Antigravity CLI statusLine bridge..."
mkdir -p "$CLI_DIR"
cp "$PROJECT_DIR/Scripts/statusline-bridge.sh" "$BRIDGE_DST"
chmod 700 "$BRIDGE_DST"

echo "==> 2/3 Updating ~/.gemini/antigravity-cli/settings.json (preserving existing settings)..."
python3 - "$SETTINGS_FILE" << 'PY'
import json, os, sys

settings_path = sys.argv[1]
data = {}
if os.path.exists(settings_path):
    with open(settings_path, "r", encoding="utf-8") as f:
        try:
            data = json.load(f)
        except json.JSONDecodeError:
            backup = settings_path + ".bak"
            os.replace(settings_path, backup)
            print(f"    Backed up invalid settings.json to {backup}")
            data = {}

data["statusLine"] = {
    "type": "command",
    "command": "~/.gemini/antigravity-cli/statusline-bridge.sh",
    "enabled": True,
    "stack_with_default": True,
}

tmp_path = settings_path + ".tmp"
with open(tmp_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
os.chmod(tmp_path, 0o600)
os.replace(tmp_path, settings_path)
PY

echo "==> 3/3 Building AntigravityMonitor.app..."
chmod +x "$PROJECT_DIR/Scripts/build_app.sh"
"$PROJECT_DIR/Scripts/build_app.sh"

echo ""
echo "Installation complete!"
echo "Launch the menu bar app with:"
echo "  open \"$PROJECT_DIR/AntigravityMonitor.app\""
