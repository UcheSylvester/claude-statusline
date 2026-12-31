#!/bin/bash
# Tests for statusline.sh. Run: bash statusline.test.sh
script="$(cd "$(dirname "$0")" && pwd)/statusline.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 TZ=UTC
# Ignore any levels set by the person running the tests.
unset STATUSLINE_CONTEXT_WARN STATUSLINE_CONTEXT_CRITICAL STATUSLINE_LIMIT_WARN STATUSLINE_LIMIT_CRITICAL

GREEN=$'\033[32m' YELLOW=$'\033[33m' BOLD_RED=$'\033[1;31m' RESET=$'\033[0m'
passed=0 failed=0

check() { # name, expected, actual
  if [ "$2" = "$3" ]; then
    passed=$((passed + 1)); echo "ok   $1"
  else
    failed=$((failed + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"
  fi
}

plain="$tmp/plain folder"
repo="$tmp/local-repo"
mkdir -p "$plain" "$repo/src"
git -C "$repo" init -q
git -C "$repo" symbolic-ref HEAD refs/heads/feat/login
git -C "$repo" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m init

run() { # jq filter that changes the default payload
  jq -n --arg plain "$plain" --arg repo "$repo" '{
    model: {display_name: "Opus 5.6"},
    workspace: {current_dir: $plain},
    context_window: {used_percentage: 10, total_input_tokens: 58214},
    cost: {total_cost_usd: 1}
  } | '"${1:-.}" | "$script" 2>&1
}

# --- Context
ctx() { check "$1" "Opus 5.6 | plain folder | $3$RESET" "$(run ".context_window.used_percentage = $2")"; }
ctx "49% is green"           49   "${GREEN}ctx 49% (58k tokens)"
ctx "49.9% is still green"   49.9 "${GREEN}ctx 49% (58k tokens)"
ctx "50% is yellow"          50   "${YELLOW}ctx 50% (58k tokens) ⚠ context rot risk"
ctx "69% is yellow"          69   "${YELLOW}ctx 69% (58k tokens) ⚠ context rot risk"
ctx "70% is red"             70   "${BOLD_RED}ctx 70% (58k tokens) ⚠ high rot risk: /compact or /clear"
ctx "100% is red"            100  "${BOLD_RED}ctx 100% (58k tokens) ⚠ high rot risk: /compact or /clear"
ctx "null context shows 0%"  null "${GREEN}ctx 0% (58k tokens)"

tokens() { check "$1" "Opus 5.6 | plain folder | ${GREEN}ctx 10% ($3 tokens)$RESET" "$(run ".context_window.total_input_tokens = $2")"; }
tokens "0 tokens"                   0     0
tokens "999 tokens stays as is"     999   999
tokens "1000 tokens becomes 1k"     1000  1k
tokens "97400 tokens becomes 97k"   97400 97k
tokens "missing tokens shows 0"     null  0

# --- Effort
check "effort is shown after the model" "Opus 5.6 (high effort) | plain folder | ${GREEN}ctx 10% (58k tokens)$RESET" \
  "$(run '.effort.level = "high"')"
check "no effort shows only the model" "Opus 5.6 | plain folder | ${GREEN}ctx 10% (58k tokens)$RESET" "$(run)"

# --- Repo and branch
ctx10="${GREEN}ctx 10% (58k tokens)$RESET"
check "origin name wins over folder" "Opus 5.6 | my-app | feat/login | $ctx10" \
  "$(run '.workspace = {current_dir: $repo, repo: {name: "my-app"}}')"
check "no remote uses repo folder, from a subfolder" "Opus 5.6 | local-repo | feat/login | $ctx10" \
  "$(run '.workspace.current_dir = $repo + "/src"')"
git -C "$repo" checkout -q --detach
sha=$(git -C "$repo" rev-parse --short HEAD)
check "detached HEAD shows short commit" "Opus 5.6 | local-repo | $sha | $ctx10" \
  "$(run '.workspace.current_dir = $repo')"

# --- Usage limits (second row). 2027-01-04 is a Monday.
five() { echo ".rate_limits.five_hour = {used_percentage: $1, resets_at: 1799077500}"; }  # Mon 3:45 PM UTC
week() { echo ".rate_limits.seven_day = {used_percentage: $1, resets_at: 1799053200}"; }  # Mon 9:00 AM UTC
row1="Opus 5.6 | plain folder | $ctx10"
nl=$'\n'
check "both limits" \
  "$row1${nl}5-hour limit: 41% used, resets 3:45 PM | weekly limit: 18% used, resets Mon 9:00 AM" \
  "$(run "$(five 41) | $(week 18)")"
check "only 5-hour limit" "$row1${nl}5-hour limit: 41% used, resets 3:45 PM" "$(run "$(five 41)")"
check "only weekly limit" "$row1${nl}weekly limit: 18% used, resets Mon 9:00 AM" "$(run "$(week 18)")"
check "0% limit is shown" "$row1${nl}5-hour limit: 0% used, resets 3:45 PM" "$(run "$(five 0)")"
check "decimal limit drops the fraction" "$row1${nl}5-hour limit: 41% used, resets 3:45 PM" "$(run "$(five 41.9)")"
check "missing reset time is left out" "$row1${nl}5-hour limit: 41% used" \
  "$(run '.rate_limits.five_hour.used_percentage = 41')"

limit_color() { check "$1" "$row1${nl}$3" "$(run "$(five "$2")")"; }
limit_color "74% limit has no color" 74 "5-hour limit: 74% used, resets 3:45 PM"
limit_color "75% limit is yellow"    75 "${YELLOW}5-hour limit: 75% used, resets 3:45 PM$RESET"
limit_color "94% limit is yellow"    94 "${YELLOW}5-hour limit: 94% used, resets 3:45 PM$RESET"
limit_color "95% limit is red"       95 "${BOLD_RED}5-hour limit: 95% used, resets 3:45 PM$RESET"
check "each limit gets its own color" \
  "$row1${nl}5-hour limit: 41% used, resets 3:45 PM | ${YELLOW}weekly limit: 80% used, resets Mon 9:00 AM$RESET" \
  "$(run "$(five 41) | $(week 80)")"

# --- Cost: only once a limit is used up
five_row="${nl}${BOLD_RED}5-hour limit: 100% used, resets 3:45 PM$RESET"
check "cost hidden at 99.9%" "$row1${nl}${BOLD_RED}5-hour limit: 99% used, resets 3:45 PM$RESET" "$(run "$(five 99.9)")"
check "cost shown when 5-hour limit is used up" "$row1 | session cost ~\$1.00$five_row" "$(run "$(five 100)")"
check "cost shown when weekly limit is used up" \
  "$row1 | session cost ~\$1.00${nl}${BOLD_RED}weekly limit: 100% used, resets Mon 9:00 AM$RESET" "$(run "$(week 100)")"
check "cost rounds to cents" "$row1 | session cost ~\$1.24$five_row" "$(run "$(five 100) | .cost.total_cost_usd = 1.2361")"
check "missing cost shows zero" "$row1 | session cost ~\$0.00$five_row" "$(run "$(five 100) | del(.cost)")"

# --- Custom levels
context_level() { # name, setting, value, context %, expected context text
  check "$1" "Opus 5.6 | plain folder | $5$RESET" \
    "$(export "$2=$3"; run ".context_window.used_percentage = $4")"
}
yellow_ctx="(58k tokens) ⚠ context rot risk"
red_ctx="(58k tokens) ⚠ high rot risk: /compact or /clear"
context_level "custom context warning: below"  STATUSLINE_CONTEXT_WARN     40  39  "${GREEN}ctx 39% (58k tokens)"
context_level "custom context warning: at"     STATUSLINE_CONTEXT_WARN     40  40  "${YELLOW}ctx 40% $yellow_ctx"
context_level "custom context critical: below" STATUSLINE_CONTEXT_CRITICAL 60  59  "${YELLOW}ctx 59% $yellow_ctx"
context_level "custom context critical: at"    STATUSLINE_CONTEXT_CRITICAL 60  60  "${BOLD_RED}ctx 60% $red_ctx"
context_level "level 0 is allowed"             STATUSLINE_CONTEXT_WARN     0   0   "${YELLOW}ctx 0% $yellow_ctx"
context_level "level 100 is allowed"           STATUSLINE_CONTEXT_CRITICAL 100 99  "${YELLOW}ctx 99% $yellow_ctx"
for bad in abc 150 -5 40.5 050 ""; do
  context_level "invalid level '$bad' uses the default: below" STATUSLINE_CONTEXT_WARN "$bad" 49 "${GREEN}ctx 49% (58k tokens)"
  context_level "invalid level '$bad' uses the default: at"    STATUSLINE_CONTEXT_WARN "$bad" 50 "${YELLOW}ctx 50% $yellow_ctx"
done

limit_level() { # name, setting, value, limit %, expected limit text
  check "$1" "$row1${nl}$5" "$(export "$2=$3"; run "$(five "$4")")"
}
limit_level "custom limit warning: below"  STATUSLINE_LIMIT_WARN     60 59 "5-hour limit: 59% used, resets 3:45 PM"
limit_level "custom limit warning: at"     STATUSLINE_LIMIT_WARN     60 60 "${YELLOW}5-hour limit: 60% used, resets 3:45 PM$RESET"
limit_level "custom limit critical: below" STATUSLINE_LIMIT_CRITICAL 90 89 "${YELLOW}5-hour limit: 89% used, resets 3:45 PM$RESET"
limit_level "custom limit critical: at"    STATUSLINE_LIMIT_CRITICAL 90 90 "${BOLD_RED}5-hour limit: 90% used, resets 3:45 PM$RESET"

echo '{}' | "$script" >/dev/null 2>&1
check "empty input still exits 0" 0 $?

echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
