#!/usr/bin/env bash
#
# claude_plugins.sh — install Claude Code + plugins: claude-mem, caveman, ponytail.
# Idempotent: safe to re-run.
# Usage: claude_plugins.sh [config_dir ...]   (default: ~/.claude-avilpage)
#
set -euo pipefail

command -v claude >/dev/null 2>&1 || curl -fsSL https://claude.ai/install.sh | bash
export PATH="$HOME/.local/bin:$PATH"

DIRS=("$@")
[ ${#DIRS[@]} -eq 0 ] && DIRS=("$HOME/.claude-avilpage")

# marketplace-name  github-repo  plugin
PLUGINS=(
  "thedotmack thedotmack/claude-mem claude-mem"
  "caveman    JuliusBrussee/caveman    caveman"
  "ponytail   DietrichGebert/ponytail  ponytail"
)

for dir in "${DIRS[@]}"; do
  echo "##### CLAUDE_CONFIG_DIR=$dir"
  export CLAUDE_CONFIG_DIR="$dir"
  unset ANTHROPIC_API_KEY
  for entry in "${PLUGINS[@]}"; do
    read -r market repo plugin <<<"$entry"
    echo "==> $plugin"
    claude plugin marketplace add "$repo" || true   # already added is fine
    claude plugin install "${plugin}@${market}"
  done
  claude plugin list
  # statusline: reuse ~/.claude/statusline.sh (config-dir aware)
  settings="$dir/settings.json"; [ -f "$settings" ] || echo '{}' > "$settings"
  jq --arg c "bash \"$HOME/.claude/statusline.sh\"" '.statusLine={type:"command",command:$c}' "$settings" > "$settings.tmp" && mv "$settings.tmp" "$settings"
done
