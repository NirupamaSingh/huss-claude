#!/bin/bash
# Installs huss: the huss huss sound while Claude thinks, plus a floating 🎤 button.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
DIR="$HOME/.claude/huss"
APP="$DIR/HussButton.app"
SETTINGS="$HOME/.claude/settings.json"
AGENT="$HOME/Library/LaunchAgents/local.huss.button.plist"
say_step() { printf '\n\033[1m%s\033[0m\n' "$1"; }

[ "$(uname)" = "Darwin" ] || { echo "huss only runs on macOS."; exit 1; }
command -v swiftc >/dev/null || { echo "Needs Apple's command line tools. Run: xcode-select --install"; exit 1; }
command -v jq >/dev/null || { echo "Needs jq (built into macOS 15+, or: brew install jq)."; exit 1; }

say_step "1/4 Copying the sound script to $DIR"
mkdir -p "$DIR"
cp "$REPO/scripts/huss.sh" "$DIR/huss.sh"
chmod +x "$DIR/huss.sh"
# Use the bundled clip unless you already have your own.
have=""; for f in "$DIR"/huss.{mp3,m4a,wav,aiff}; do [ -f "$f" ] && have=1; done
[ -n "$have" ] || cp "$REPO/sounds/huss.mp3" "$DIR/huss.mp3"
[ -f "$DIR/chat-labels" ] || printf '# Names of the button Claude shows while a Chat reply is being written.\n# One per line. Check yours with: %s --dump\nstop response\nstop generating\nstop streaming\nstop\n' "$APP/Contents/MacOS/HussButton" > "$DIR/chat-labels"

say_step "2/4 Building the floating 🎤 button"
mkdir -p "$APP/Contents/MacOS"
swiftc -O "$REPO/app/main.swift" -o "$APP/Contents/MacOS/HussButton"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>HussButton</string>
<key>CFBundleIdentifier</key><string>local.huss.button</string>
<key>CFBundleExecutable</key><string>HussButton</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force -s - --identifier local.huss.button "$APP" 2>/dev/null || true

say_step "3/4 Adding Claude Code hooks to $SETTINGS"
mkdir -p "$(dirname "$SETTINGS")"
[ -s "$SETTINGS" ] || echo '{}' > "$SETTINGS"
cp "$SETTINGS" "$SETTINGS.huss-backup"
tmp="$(mktemp)"
jq --arg on "$DIR/huss.sh start" --arg off "$DIR/huss.sh stop" '
  def ours(c): {"hooks":[{"type":"command","command":c,"timeout":5}]};
  def put(ev; c): .hooks[ev] = (((.hooks[ev]) // [])
      | map(select((.hooks | tostring | contains("huss/huss.sh")) | not))) + [ours(c)];
  .hooks = (.hooks // {})
  | put("UserPromptSubmit"; $on)
  | put("Stop"; $off) | put("StopFailure"; $off)
  | put("Notification"; $off) | put("SessionEnd"; $off)
' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
echo "Backup of your old settings: $SETTINGS.huss-backup"

say_step "4/4 Starting the button now and at every login"
pkill -x HussButton 2>/dev/null || true
mkdir -p "$(dirname "$AGENT")"
cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>local.huss.button</string>
<key>ProgramArguments</key><array><string>$APP/Contents/MacOS/HussButton</string></array>
<key>RunAtLoad</key><true/>
</dict></plist>
PLIST
launchctl bootout "gui/$(id -u)/local.huss.button" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$AGENT"

echo
clip=""; for f in "$DIR"/huss.{mp3,m4a,wav,aiff}; do [ -f "$f" ] && clip="$f"; done
if [ -n "$clip" ]; then
  echo "✅ Done. Your sound clip is in place."
else
  echo "✅ Done. No sound clip yet, so you'll hear a robot voice saying \"huss huss huss\"."
  echo "   Add the real one with ./get-sound.sh, or drop your own clip at $DIR/huss.mp3"
fi
echo
echo "• Code tab: works in new Claude Code sessions."
echo "• Chat tab: allow HussButton when macOS asks for Accessibility permission"
echo "  (System Settings → Privacy & Security → Accessibility)."
echo "• The 🎤 floats only while Claude is in front. Click to mute, drag to move."
