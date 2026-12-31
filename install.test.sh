#!/bin/bash
# Tests for install.sh. Run: bash install.test.sh
# Every test uses a temporary home folder, never your real one.
repo="$(cd "$(dirname "$0")" && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset CLAUDE_CONFIG_DIR

passed=0 failed=0
check() { # name, expected, actual
  if [ "$2" = "$3" ]; then
    passed=$((passed + 1)); echo "ok   $1"
  else
    failed=$((failed + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"
  fi
}

count=0
new_home() { # starts a test with an empty home folder that has a space in its name
  count=$((count + 1)); home="$tmp/home $count"; claude="$home/.claude"; mkdir -p "$claude"
}
install() { HOME="$home" bash "$repo/install.sh" 2>&1; }
setting() { jq -c "$1" "$claude/settings.json" 2>&1; }
backups() { cat "$claude/$1".backup-* 2>/dev/null; }
same_script() { cmp -s "$repo/statusline.sh" "$claude/statusline.sh" && echo same || echo different; }

our_setting='{"type":"command","command":"~/.claude/statusline.sh"}'

# --- New install
new_home; rmdir "$claude"; install >/dev/null
check "new install without a .claude folder copies the script" same "$(same_script)"
check "new install without settings.json creates it" "{\"statusLine\":$our_setting}" "$(setting .)"
check "the installed command works" "Opus 5.6 | src | ctx 5% (0 tokens)" "$(
  echo '{"model":{"display_name":"Opus 5.6"},"workspace":{"current_dir":"/nowhere/src"},"context_window":{"used_percentage":5}}' |
    HOME="$home" sh -c "$(jq -r .statusLine.command "$claude/settings.json")" 2>&1 | sed $'s/\033\\[[0-9;]*m//g')"

new_home; : >"$claude/settings.json"; install >/dev/null
check "an empty settings.json is filled in" "{\"statusLine\":$our_setting}" "$(setting .)"

new_home; echo '{"theme":"auto","env":{"A":"1"}}' >"$claude/settings.json"; install >/dev/null
check "other settings are kept" "{\"theme\":\"auto\",\"env\":{\"A\":\"1\"},\"statusLine\":$our_setting}" "$(setting .)"
check "settings.json is backed up" '{"theme":"auto","env":{"A":"1"}}' "$(backups settings.json)"

new_home; echo '{"theme":"auto"}' >"$home/dotfile.json"; ln -s "$home/dotfile.json" "$claude/settings.json"; install >/dev/null
check "a linked settings.json stays a link" "link $our_setting" \
  "$([ -L "$claude/settings.json" ] && echo link) $(jq -c .statusLine "$home/dotfile.json")"

new_home; custom="$home/my config"; CLAUDE_CONFIG_DIR="$custom" install >/dev/null
check "CLAUDE_CONFIG_DIR is used, even with a space" "src | ctx 0% (0 tokens)" "$(
  echo '{"workspace":{"current_dir":"/nowhere/src"}}' |
    sh -c "$(jq -r .statusLine.command "$custom/settings.json" 2>&1)" 2>&1 | sed $'s/\033\\[[0-9;]*m//g; s/^Claude | //')"

# --- Updating
new_home; install >/dev/null
echo "# my edit" >>"$claude/statusline.sh"; edited=$(cat "$claude/statusline.sh" 2>/dev/null)
jq '.statusLine.padding = 2' "$claude/settings.json" >"$tmp/s" 2>/dev/null && cp "$tmp/s" "$claude/settings.json"
install >/dev/null
check "running it again updates our script" same "$(same_script)"
check "the old script is backed up" "$edited" "$(backups statusline.sh)"
check "updating keeps the status line options" 2 "$(setting .statusLine.padding)"

new_home; install >/dev/null; install >/dev/null
check "running it with nothing to update makes no backups" $'settings.json\nstatusline.sh' "$(ls "$claude")"

# --- Refusing to install: explain why and change nothing
refuses() { # name, part of the message
  cp -R "$claude" "$tmp/before $count"
  local output status
  output=$(install); status=$?
  case $output in *"$2"*) output="explains" ;; esac
  check "$1" "exit 1, explains, unchanged" \
    "exit $status, $output, $(diff -r "$tmp/before $count" "$claude" >/dev/null && echo unchanged || echo changed)"
}

new_home; mkdir "$tmp/no-tools"; bash_path=$(command -v bash)
install() { HOME="$home" PATH="$tmp/no-tools" "$bash_path" "$repo/install.sh" 2>&1; }
refuses "stops when jq is missing" "jq"
install() { HOME="$home" bash "$repo/install.sh" 2>&1; }

new_home; echo '{"theme": ' >"$claude/settings.json"
refuses "stops when settings.json is not valid JSON" "not a valid"
new_home; echo '[]' >"$claude/settings.json"
refuses "stops when settings.json is not a JSON object" "not a valid"
new_home; echo '{"statusLine":{"type":"command","command":"other"}}' >"$claude/settings.json"
refuses "stops when another status line is set" "another status line"
new_home; echo 'echo mine' >"$claude/statusline.sh"
refuses "stops when someone else's statusline.sh exists" "different statusline.sh"

# --- Installing without a clone: curl ... | bash
site="$tmp/site"; mkdir "$site"; cp "$repo/statusline.sh" "$site/"
empty_folder="$tmp/empty"; mkdir "$empty_folder"
piped() { # reads the installer from standard input, as "curl ... | bash" does
  (cd "$empty_folder" && HOME="$home" STATUSLINE_URL="file://$site" bash 2>&1)
}
install() { piped <"$repo/install.sh"; }

new_home; install >/dev/null
check "piped install downloads the script" same "$(same_script)"
check "piped install turns it on" "$our_setting" "$(setting .statusLine)"

new_home; sed '$d' "$repo/install.sh" | piped >/dev/null
check "a cut-off installer changes nothing" "" "$(ls "$claude")"

new_home; echo '<html>Please sign in</html>' >"$site/statusline.sh"
refuses "stops when the download is not our script" "download"
new_home; rm "$site/statusline.sh"
refuses "stops when the download fails" "download"

echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
