#!/usr/bin/env bash
set -e

CLAUDE_DIR="$HOME/.claude"
DEST="$CLAUDE_DIR/statusline-command.sh"
SETTINGS="$CLAUDE_DIR/settings.json"

echo "Claude Context Bar — Statusline Installer"
echo ""

# Ensure ~/.claude exists
mkdir -p "$CLAUDE_DIR"

# 1. Write the statusline script directly (portable — no path resolution needed)
cat > "$DEST" << 'STATUSLINE'
#!/bin/bash
# Claude Code statusline - 2-line display with context bar
input=$(cat)

DIR=$(echo "$input" | jq -r '.workspace.current_dir // empty' | xargs basename 2>/dev/null)
MODEL=$(echo "$input" | jq -r '.model.display_name // empty')
PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0')

# Git branch + changes
BRANCH=""
CHANGES=""
if [ -d ".git" ] || git rev-parse --git-dir >/dev/null 2>&1; then
  BRANCH=$(git branch --show-current 2>/dev/null)
  CHG=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  [ "$CHG" -gt 0 ] && CHANGES=" ($CHG)"
fi

# Context bar (20 chars)
ctx_int=${PCT%.*}
ctx_int=${ctx_int:-0}
filled=$(( ctx_int * 20 / 100 ))
[ $filled -gt 20 ] && filled=20
empty=$(( 20 - filled ))
bar=""
[ $filled -gt 0 ] && bar=$(printf '█%.0s' $(seq 1 $filled))
[ $empty -gt 0 ] && bar+=$(printf '░%.0s' $(seq 1 $empty))

# Line 1: model + dir + branch
echo "[$MODEL] 📁 $DIR | 🌿 ${BRANCH}${CHANGES}"
# Line 2: context bar with color (green <50%, amber 50-79%, red 80%+)
if [ "$ctx_int" -lt 50 ]; then
  C="\033[32m"
elif [ "$ctx_int" -lt 80 ]; then
  C="\033[33m"
else
  C="\033[31m"
fi
R="\033[0m"
printf "ctx:[${C}${bar}${R}] ${C}${PCT}%%${R}\n"
STATUSLINE

chmod +x "$DEST"
echo "  Copied statusline-command.sh → $DEST"

# 2. Patch settings.json if statusLine not already configured
if [ ! -f "$SETTINGS" ]; then
  echo '{}' > "$SETTINGS"
fi

if jq -e '.statusLine' "$SETTINGS" >/dev/null 2>&1; then
  echo "  statusLine already configured in $SETTINGS — skipping"
else
  TMP=$(mktemp)
  jq '. + {"statusLine": {"type": "command", "command": "bash ~/.claude/statusline-command.sh"}}' "$SETTINGS" > "$TMP"
  mv "$TMP" "$SETTINGS"
  echo "  Added statusLine config to $SETTINGS"
fi

echo ""
echo "Done! Restart Claude Code to see the context bar."
echo ""
echo "  Your statusline will show:"
echo "  [Model] 📁 project | 🌿 branch (changes)"
echo "  ctx:[███░░░░░░░░░░░░░░░░░] 16%"
echo ""
echo "  Colors: green (<50%) | amber (50-79%) | red (80%+)"
echo ""
echo "  Note: If a project has its own statusLine in .claude/settings.local.json,"
echo "  that takes precedence. Update that file too if needed."
