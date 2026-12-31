#!/bin/bash
# Installs or updates the status line, from a clone or with "curl ... | bash".
# Tests: bash install.test.sh
set -euo pipefail

stop() { echo "$1 Nothing was changed." >&2; exit 1; }
backup() { cp -p "$1" "$1.backup-$(date +%Y%m%d-%H%M%S)"; }

# Everything runs from main, called on the last line, so a cut-off download does nothing.
main() { # path of this file, empty when run with "curl ... | bash"
  local marker="github.com/UcheSylvester/claude-statusline" # a line in our script, so we never replace someone else's
  local url="${STATUSLINE_URL:-https://raw.githubusercontent.com/UcheSylvester/claude-statusline/main}"
  local dir command settings script latest current="" old="{}" new

  command -v jq >/dev/null || stop "jq is missing. Install it (https://jqlang.org/download), then try again."

  if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
    dir=$CLAUDE_CONFIG_DIR
    command="\"$dir/statusline.sh\""
  else
    dir=$HOME/.claude
    command="~/.claude/statusline.sh"
  fi
  settings=$dir/settings.json
  script=$dir/statusline.sh

  # Run every check before changing anything.
  if [ -s "$settings" ]; then
    jq -e 'type == "object"' "$settings" >/dev/null 2>&1 || stop "$settings is not a valid settings file."
    current=$(jq -r '.statusLine // empty | .command? // "unknown"' "$settings")
  fi
  if [ -n "$current" ] && [ "$current" != "$command" ]; then
    stop "You already use another status line: $current. Remove \"statusLine\" from $settings to use this one."
  fi
  if [ -e "$script" ] && ! grep -q "$marker" "$script"; then
    stop "You already have a different statusline.sh. Move or rename $script to use this one."
  fi

  if [ -n "$1" ]; then
    latest=$(cat "$(dirname "$1")/statusline.sh")
  else
    latest=$(curl -fsSL "$url/statusline.sh") || stop "The download failed."
    [[ $latest == *"$marker"* ]] || stop "The download is not the status line script."
  fi

  mkdir -p "$dir"
  if [ ! -e "$script" ] || [ "$latest" != "$(cat "$script")" ]; then
    [ ! -e "$script" ] || backup "$script"
    printf '%s\n' "$latest" >"$script"
    chmod +x "$script"
  fi

  if [ -z "$current" ]; then
    if [ -s "$settings" ]; then
      backup "$settings"
      old=$(cat "$settings")
    fi
    new=$(jq --arg command "$command" '.statusLine = {type: "command", command: $command}' <<<"$old")
    printf '%s\n' "$new" >"$settings" # writing in place keeps a linked settings file linked
  fi

  echo "The status line is installed. It appears after Claude's next reply."
}

main "${BASH_SOURCE[0]:-}"
