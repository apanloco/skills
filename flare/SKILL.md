---
name: flare
description: Push a short notification to the user's phone (ntfy). Use when the user asks to be
  texted, pinged or notified on their phone ("ping me when the build is done", "send a flare"), or when a long task
  they asked to hear about finishes or needs their decision while they are away.
---

# flare

Send with `~/.claude/skills/flare/send.sh "<message>"`.

- Run it from the project's folder: the topic is `<project>-<secret>` and the title is the project, where the
  project is that repo's (or folder's) name. `FLARE_TITLE=...` overrides the title, `FLARE_TOPIC=...` the topic.
- A flare reaches the phone only once the user has subscribed to that project's topic. If `send.sh` says the project
  is not set up, run `~/.claude/skills/flare/send.sh --setup` from the project (it copies the topic to the clipboard
  and records the project in `~/.config/flare/projects`; it never prints the topic). Ask the user to add the topic in
  the ntfy app: +, paste as Topic, Subscribe. The iPhone pastes the Mac's clipboard only with Handoff on (Universal
  Clipboard, ~2 minutes); otherwise they read it with `! pbpaste` and type it. Then send a test flare.
- One line, under ~200 characters, plain text. Lead with what they'd act on: "C1 install failed: ares timeout" beats
  "task done".
- Send only when asked, or when something they asked to hear about happens. Never for routine progress or a quick
  answer they're watching for.
- Never put secrets, tokens, passwords, keys or other private details in a message: anyone who knows the topic can
  read it.
- Never print or post the topic name.
- To text when a background job ends, run it with `run_in_background` and call `send.sh` when you are notified, or
  chain it: `long-job; ~/.claude/skills/flare/send.sh "long-job exited $?"`.

## Setup (once per machine)

- `~/.config/flare/secret`: a random string (e.g. 14 chars a-z0-9), one line, outside any repo. Never print it.
- `~/.config/flare/server`: optional, for a self-hosted ntfy (default `https://ntfy.sh`).

## Errors

- Exit 3: no secret in `~/.config/flare/secret`.
- curl error: network down or ntfy rate-limited; nothing was sent.
