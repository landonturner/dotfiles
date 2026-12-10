#!/bin/bash
# Send a macOS notification for a Claude Code hook event.
# Usage: notify.sh <message> <sound>
#   message: notification body
#   sound:   macOS sound name (e.g. Ping, Glass), or "none" for a silent banner
# When invoked inside tmux, the banner subtitle shows the session/window and
# clicking it jumps tmux there and raises Ghostty.

set -u

msg=${1:-'Claude Code'}
sound=${2:-Ping}

TN=/opt/homebrew/bin/terminal-notifier
TMUX=/opt/homebrew/bin/tmux
TERMINAL_BUNDLE=com.mitchellh.ghostty

# Omit -sound entirely for a silent banner.
sound_args=(-sound "$sound")
if [ "$sound" = none ]; then
  sound_args=()
fi

# Send with terminal-notifier; if it fails (missing, or macOS refuses it
# notification permission, as with the ad-hoc-signed Homebrew build on
# macOS 26), fall back to osascript. The fallback banner has no click action.
tn() {
  "$TN" "$@" >/dev/null 2>&1 && return 0
  osascript - "$msg" "${label:-}" "$sound" >/dev/null 2>&1 <<'APPLESCRIPT'
on run argv
  set {m, sub, snd} to argv
  if snd is "none" then
    display notification m with title "Claude Code" subtitle sub
  else
    display notification m with title "Claude Code" subtitle sub sound name snd
  end if
end run
APPLESCRIPT
}

if [ -n "${TMUX_PANE:-}" ]; then
  target=$("$TMUX" display-message -p -t "$TMUX_PANE" '#S:#I' 2>/dev/null)
  label=$("$TMUX" display-message -p -t "$TMUX_PANE" '#S:#I #W' 2>/dev/null)
  tn \
    -title 'Claude Code' \
    -subtitle "$label" \
    -message "$msg" \
    ${sound_args[@]+"${sound_args[@]}"} \
    -activate "$TERMINAL_BUNDLE" \
    -execute "$TMUX select-window -t '$target'" \
    -group "claude-$target" >/dev/null 2>&1
elif [ -n "${REX_BLOCK:-}" ]; then
  # Inside Rex: the subtitle names the session and the pane's title, and
  # clicking the banner jumps to that pane (see rex-jump.sh).
  REX=$(command -v rex 2>/dev/null)
  if [ -z "$REX" ]; then
    REX="$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
  fi
  JQ=$(command -v jq 2>/dev/null || echo /opt/homebrew/bin/jq)
  session=$("$REX" whoami --json 2>/dev/null | "$JQ" -r '.session_id // empty')
  session_label=""
  if [ -n "$session" ]; then
    session_label=$("$REX" session inspect "$session" --json 2>/dev/null | "$JQ" -r '.label // empty')
  fi
  pane_title=$("$REX" block call -b "$REX_BLOCK" title 2>/dev/null | "$JQ" -r '.title // empty')
  label=$session_label
  if [ -n "$pane_title" ]; then
    label="${label:+$label · }$pane_title"
  fi
  tn \
    -title 'Claude Code' \
    -subtitle "${label:-Rex}" \
    -message "$msg" \
    ${sound_args[@]+"${sound_args[@]}"} \
    -execute "'$HOME/.claude/hooks/rex-jump.sh' '$REX_BLOCK' '$session'" \
    -group "claude-$REX_BLOCK" >/dev/null 2>&1
else
  tn -title 'Claude Code' -message "$msg" ${sound_args[@]+"${sound_args[@]}"} >/dev/null 2>&1
fi
