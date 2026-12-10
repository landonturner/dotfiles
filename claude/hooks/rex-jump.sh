#!/bin/bash
# Bring a Rex pane to the front. Run when a Claude Code notification is clicked.
# Usage: rex-jump.sh <block-id> <session-id>
#
# Focuses the pane's tab, asks the Rex app to show its session, and raises Rex.
# Showing the session only works with Remote Control on (Rex > Settings >
# General); without it, Rex still comes forward with the pane focused in its
# session.

set -u
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

block=${1:?block id}
session=${2:-}

REX=$(command -v rex 2>/dev/null)
if [ -z "$REX" ]; then
  REX="$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
fi

"$REX" focus "$block" >/dev/null 2>&1

if [ -n "$session" ]; then
  client=$("$REX" client ls --json 2>/dev/null \
    | jq -r '[.clients[] | select(.info.kind == "app" and .connection_state == "connected")][0].client_id // empty')
  if [ -n "$client" ]; then
    "$REX" -C "$client" do session.select session_id="$session" >/dev/null 2>&1
  fi
fi

open -b com.superlogical.rex
