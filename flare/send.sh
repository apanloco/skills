#!/bin/sh
# flare: push a notification to the user's phone through ntfy.
# Usage: send.sh "message"
#        send.sh --setup    copy this project's topic to the clipboard and mark the project as set up
# Config lives outside the repo, in ~/.config/flare/:
#   secret  random string; the topic is <project>-<secret> (anyone who knows a topic can read it)
#           $FLARE_TOPIC overrides the whole topic name
#   server  optional, default https://ntfy.sh                                     or $FLARE_SERVER
# The notification title is the project: the git repo (or folder) it runs in, or $FLARE_TITLE.
set -eu

msg=${1:-}
[ -n "$msg" ] || { echo "usage: send.sh \"message\" | --setup" >&2; exit 2; }

conf="$HOME/.config/flare"
read_conf() { [ -r "$conf/$1" ] && head -n1 "$conf/$1" | tr -d '[:space:]' || true; }
secret=$(read_conf secret)
server=${FLARE_SERVER:-$(read_conf server)}
server=${server:-https://ntfy.sh}
root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
title=${FLARE_TITLE:-$(basename "$root")}
project=$(printf '%s' "$(basename "$root")" | LC_ALL=C tr -c 'A-Za-z0-9_-' '-')
topic=${FLARE_TOPIC:-${secret:+$project-$secret}}
[ -n "$topic" ] || { echo "flare: put a random string in $conf/secret first" >&2; exit 3; }

# Projects the user has subscribed to in the ntfy app, one per line.
known="$conf/projects"
if [ "$msg" = "--setup" ]; then
  printf '%s' "$topic" | pbcopy
  grep -qxF "$project" "$known" 2>/dev/null || echo "$project" >> "$known"
  echo "flare: topic for '$project' copied to the clipboard; subscribe to it in the ntfy app (+, paste as Topic)"
  exit 0
fi
if ! grep -qxF "$project" "$known" 2>/dev/null; then
  echo "flare: '$project' is not set up; the user may not be subscribed. Run send.sh --setup and ask them to subscribe." >&2
fi

curl -sS --fail --max-time 15 -H "Title: $title" --data-binary "$msg" "$server/$topic" >/dev/null
echo "flare: sent"
