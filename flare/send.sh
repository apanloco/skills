#!/bin/sh
# flare: push a notification to the user's phone through ntfy.
# Usage: send.sh "message"
#        send.sh --setup    hand over this project's topic (clipboard on macOS, QR code on Linux) and mark it as set up
# Config lives outside the repo, in ~/.config/flare/:
#   secret  random string; the topic is <project>-<secret> (anyone who knows a topic can read it)
#           $FLARE_TOPIC overrides the whole topic name
#   groups  optional, one absolute directory per line; all projects below it share the topic <directory name>-<secret>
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
root=$(git worktree list --porcelain 2>/dev/null | sed -n '1s/^worktree //p')
root=${root:-$(pwd)}
title=${FLARE_TITLE:-$(basename "$root")}
channel=$root
if [ -r "$conf/groups" ]; then
  while IFS= read -r group; do
    [ -n "$group" ] || continue
    case "$root/" in "${group%/}"/*) channel=${group%/} ;; esac
  done < "$conf/groups"
fi
project=$(printf '%s' "$(basename "$channel")" | LC_ALL=C tr -c 'A-Za-z0-9_-' '-')
topic=${FLARE_TOPIC:-${secret:+$project-$secret}}
[ -n "$topic" ] || { echo "flare: put a random string in $conf/secret first" >&2; exit 3; }

# Projects the user has subscribed to in the ntfy app, one per line.
known="$conf/projects"
if [ "$msg" = "--setup" ]; then
  if command -v pbcopy >/dev/null; then
    printf '%s' "$topic" | pbcopy
    where="copied to the clipboard"
  else
    qr="${XDG_RUNTIME_DIR:?}/flare-topic.png"
    printf '%s' "$topic" | (umask 077; qrencode -s 12 -o "$qr")
    xdg-open "$qr" >/dev/null 2>&1 &
    where="shown as a QR code ($qr)"
  fi
  grep -qxF "$project" "$known" 2>/dev/null || echo "$project" >> "$known"
  echo "flare: topic for '$project' $where; subscribe to it in the ntfy app (+, paste as Topic)"
  exit 0
fi
if ! grep -qxF "$project" "$known" 2>/dev/null; then
  echo "flare: '$project' is not set up; the user may not be subscribed. Run send.sh --setup and ask them to subscribe." >&2
fi

curl -sS --fail --max-time 15 -H "Title: $title" --data-binary "$msg" "$server/$topic" >/dev/null
echo "flare: sent"
