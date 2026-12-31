#!/bin/bash
# Claude Code status line
# https://github.com/UcheSylvester/claude-statusline (install.sh looks for this line)
# Row 1: model (effort) | repo | branch | context used | session cost (only once a usage limit is used up)
# Row 2: 5-hour and weekly usage limits, when Claude Code sends them
# Tests: bash statusline.test.sh
export LC_ALL=C # so costs and times always use the same format

GREEN=$'\033[32m' YELLOW=$'\033[33m' BOLD_RED=$'\033[1;31m' RESET=$'\033[0m'

warning_level() { # custom value, default; anything but a whole number from 0 to 100 uses the default
  if [[ $1 =~ ^([0-9]|[1-9][0-9]|100)$ ]]; then echo "$1"; else echo "$2"; fi
}

# Set these in the "env" block of ~/.claude/settings.json to change them.
WARN_AT=$(warning_level "$STATUSLINE_CONTEXT_WARN" 50)
CRITICAL_AT=$(warning_level "$STATUSLINE_CONTEXT_CRITICAL" 70)
LIMIT_WARN_AT=$(warning_level "$STATUSLINE_LIMIT_WARN" 75)
LIMIT_CRITICAL_AT=$(warning_level "$STATUSLINE_LIMIT_CRITICAL" 95)

format_time() { # epoch seconds, time format
  date -r "$1" "$2" 2>/dev/null || # macOS
    date -d "@$1" "$2"             # Linux
}

limit_text() { # label, % used, reset time (epoch seconds), time format
  [ -n "$2" ] || return
  local color="" resets=""
  if   (( $2 >= LIMIT_CRITICAL_AT )); then color=$BOLD_RED
  elif (( $2 >= LIMIT_WARN_AT ));     then color=$YELLOW
  fi
  [ -z "$3" ] || resets=", resets $(format_time "$3" "$4")"
  printf '%s%s: %s%% used%s%s' "$color" "$1" "$2" "$resets" "${color:+$RESET}"
}

# \x1f separates fields because, unlike tabs, it keeps empty ones in place.
IFS=$'\x1f' read -r model effort dir repo pct tokens cost five_pct five_reset week_pct week_reset < <(jq -r '[
  .model.display_name // "Claude",
  .effort.level // "",
  .workspace.current_dir // .cwd // "",
  .workspace.repo.name // "",
  (.context_window.used_percentage // 0 | floor),
  .context_window.total_input_tokens // 0,
  .cost.total_cost_usd // 0,
  (.rate_limits | .five_hour, .seven_day | .used_percentage, .resets_at | if . then floor else "" end)
] | map(tostring) | join("\u001f")')
dir=${dir:-$PWD}

branch=$(git -C "$dir" branch --show-current 2>/dev/null)
[ -n "$branch" ] || branch=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null)

if [ -z "$repo" ]; then
  root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)
  repo=$(basename "${root:-$dir}")
fi

if   (( pct >= CRITICAL_AT )); then color=$BOLD_RED; warn=" ⚠ high rot risk: /compact or /clear"
elif (( pct >= WARN_AT ));     then color=$YELLOW;   warn=" ⚠ context rot risk"
else                                color=$GREEN;    warn=""
fi

if (( tokens >= 1000 )); then used="$(( tokens / 1000 ))k"; else used=$tokens; fi

cost_text=""
if (( ${five_pct:-0} >= 100 || ${week_pct:-0} >= 100 )); then
  printf -v cost_text ' | session cost ~$%.2f' "$cost"
fi

printf '%s | %s | %s%sctx %s%% (%s tokens)%s%s%s\n' \
  "$model${effort:+ ($effort effort)}" "$repo" "${branch:+$branch | }" "$color" "$pct" "$used" "$warn" "$RESET" "$cost_text"

five=$(limit_text "5-hour limit" "$five_pct" "$five_reset" "+%-I:%M %p")
week=$(limit_text "weekly limit" "$week_pct" "$week_reset" "+%a %-I:%M %p")
if [ -n "$five$week" ]; then echo "$five${five:+${week:+ | }}$week"; fi
