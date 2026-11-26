#!/bin/bash
# Removes huss: the button, the login item, the Claude Code hooks and ~/.claude/huss.
set -uo pipefail
DIR="$HOME/.claude/huss"
SETTINGS="$HOME/.claude/settings.json"
AGENT="$HOME/Library/LaunchAgents/local.huss.button.plist"

launchctl bootout "gui/$(id -u)/local.huss.button" 2>/dev/null
pkill -x HussButton 2>/dev/null
rm -f "$AGENT"
[ -x "$DIR/huss.sh" ] && "$DIR/huss.sh" stop

if [ -f "$SETTINGS" ] && command -v jq >/dev/null; then
  tmp="$(mktemp)"
  jq 'if .hooks then .hooks |= (with_entries(.value |= map(select((.hooks | tostring | contains("huss/huss.sh")) | not)))
       | with_entries(select(.value | length > 0))) else . end' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
  echo "Removed huss hooks from $SETTINGS"
fi

rm -rf "$DIR"
echo "huss is uninstalled. You can remove Accessibility permission for HussButton in System Settings."
