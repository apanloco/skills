---
name: drive
description: Drive a change from ticket to merge-ready GitHub PR - its own git worktree, a Jira or GitHub ticket, a
  draft PR with a green pipeline, optionally crucible, then code-owner review - and close out the ticket and worktree
  once merged. Use when the user gives a Jira key or GitHub issue, asks for a change that should be tracked, asks to
  open or push a PR toward merge, or says a driven PR is merged.
argument-hint: "[resume | fresh] [<Jira key> | #<issue> | <issue URL> | <PR number> | <PR URL> | <description>] [crucible]"
---

# Drive

The argument picks where to start:

- a Jira key (`ABC-123`), `#123` or a GitHub issue URL: start or resume that ticket.
- a PR number or URL: resume that PR, as in step 3. A `#123` that is a PR, not an issue, counts as one.
- a description: create a ticket first, then start it.
- nothing: on a branch with an open PR, resume that PR; otherwise drive the work in the current checkout without a
  ticket, skipping every ticket step below.
- `resume`, with a ticket: never start fresh. Resume its worktree or the open PR that names it, without asking; stop
  if it has neither.
- `fresh`, with a ticket: start fresh even when an open PR names it, without asking. When its worktree exists, ask
  whether to discard it, listing any uncommitted or unpushed work in it. On yes, remove it with
  `git worktree remove --force` and delete its local branch; on no, keep it and resume.
- `crucible`, with any of the above: run the Crucible phase before code-owner review.

The ticket lives in Jira when the repo's AGENTS.md names a Jira project, and in the repo's GitHub issues otherwise.
Call Jira with `jira-api` and GitHub with `gh`. Ticket changes this skill makes need no confirmation: creating the
ticket, moving it to In Progress, commenting the PR link, and the close-out the repo's instructions describe.

## Start

1. The session must run in the ticket's repo. When it runs anywhere else, such as `~/fossid`, stop and tell the user to
   start Claude in that repo. When the change spans several repos, the driving one is the highest in the
   architecture, usually the one the ticket belongs to.
2. Without a ticket but with a description, draft one in the repo's tracker: for Jira the type, summary and
   description in wiki markup, for GitHub a title and a Markdown body. Create it assigned to the user (Jira:
   `/myself` gives the account id; GitHub: `--assignee @me`), then show it.
3. The worktree is `.claude/worktrees/<KEY>` for Jira, `.claude/worktrees/gh-<n>` for GitHub,
   `.claude/worktrees/pr-<n>` for a PR with no ticket, and `.claude/worktrees/<slug>` for new work with neither. Make
   sure `.claude/worktrees/` is ignored, adding it to `$(git rev-parse --git-common-dir)/info/exclude` when it is not.
   Then:
   - The worktree exists, and `fresh` was not given or the user kept it: it is your work in progress. Enter it with
     EnterWorktree (`path`) and continue where its state says.
   - A PR was given: resume it. Take the ticket from its body, if it names one. Fetch its branch and add the worktree
     on it with `git worktree add`, keeping the branch's name, then enter it with EnterWorktree (`path`). Rebase onto
     `origin/main` if it is behind, and go on from its state: a crucible review on the head commit goes to step 10,
     a PR that is ready for review to step 14, anything else to step 7.
   - A ticket was given and an open PR names it (`gh pr list --search <KEY>`, or `<n>` for GitHub): ask the user once
     whether to resume that PR or start fresh, unless `resume` or `fresh` already says. Starting fresh leaves the old
     PR as it is; name it in the new PR's body, and leave closing it to the user.
   - Otherwise start fresh: create the worktree with EnterWorktree (`name`), and rename its branch to
     `<author>/<slug>`, the slug from the ticket's summary, or from the change when there is no ticket. When the
     checkout you started in holds work, uncommitted changes or commits not on `origin/main`, carry it over:
     cherry-pick its commits (`git cherry-pick origin/main..<its HEAD>`) and squash them into one, and move
     uncommitted changes, untracked files included, with `git stash -u` there and `git stash pop` in the worktree.
     Once the work is in the worktree, reset a local `main` that held those commits to `origin/main`; leave any
     other branch as it is.
4. Read the ticket with its comments, and the repo's AGENTS.md. Move a Jira ticket to In Progress. When resuming a PR,
   also read its description, reviews and unresolved threads.

## Work

5. Work only inside the worktree, never in the repo's main checkout. Another repo gets its own worktree at
   `<repo>/.claude/worktrees/<same name>` on the same branch name, created with `git worktree add` from
   `origin/main`.
6. Keep one commit per repo: amend into it and push with `--force-with-lease`. Its title follows the repo's
   convention; with a ticket, its body ends with the Jira key, or `Fixes #<n>` for GitHub.

## Open the PR

7. Build and run the tests in debug, as the repo's instructions describe, and fix what fails: crucible starts on what
   you push, and stops when it does not build. Push with `git push -u origin HEAD` and, unless it exists, open the PR
   as a draft (`gh pr create --draft --fill`), with the Jira key or `Fixes #<n>` in its body. Comment the PR link on a
   Jira ticket; GitHub links it by itself.
8. With crucible, start it now, in parallel with the pipeline and any review bot: note the head SHA, then run crucible
   in the background from the repo's root, wrapped so you are notified when its review is posted, not only when the
   process exits: `claude -p` can stay alive after posting. Start
   `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0 claude -p "/crucible <n>" --dangerously-skip-permissions >
   <scratchpad>/crucible-<n>.log 2>&1 &` (without the variable, `claude -p` kills reviewers still running 10 minutes
   after its last turn, and nothing is posted) and, in the same `run_in_background` command, loop every 30s until the
   PR has a review on that SHA whose body ends with `*crucible <run id> · posted automatically*`, or the process has
   exited. If the review appeared first, wait a minute and stop the process.
9. Wait for the pipeline (`gh pr checks`), then fix or dismiss each review comment the PR has by then, a bot's such as
   Gemini Code Assist included, and each failing check. Handle each comment once; never ask a bot for another round.
   While crucible runs, push nothing: a moving head confuses it. Fix these together with its findings in step 10.

## Crucible

Only when asked for. One full run, then only the fixes are checked: a rerun of the whole PR mostly finds more debt and
polish, and never converges.

10. When crucible's review is posted, read it and its finding comments. If the run posted none, read the log, tell the
    user why, push the fixes from step 9, and stop. Handle each finding together with those fixes, checking its claim
    against the code first:
    - 🔴 harm, 🟡 fragile, 🟣 gap, 🔵 debt: fix it, or reply on its thread saying why it stays.
    - ⚪ polish: fix it when the fix is cheap; otherwise leave it.
    - A fragile finding that stays needs someone to accept the risk: ask the user, never accept it on their behalf.
    - Check that every test a fix adds fails without the fix.
11. Check the fixes, not the PR. Amend and push, then start fresh agents in parallel, each given the fix diff
    (`git diff <reviewed SHA> HEAD`, which also holds the fixes from step 9; do not rebase in between) and the paths to
    the worktree and the reviewer files, but not your reasoning:
    - one per fixed harm, fragile or gap finding, with its comment and the reviewers its footer names: does its
      scenario still fail at head, and is the fix correct and the simplest one?
    - one with `correctness.md` and `tests.md`: does the fix diff introduce a harm or fragile issue?
    Fix what they find and check only the new fix diff again. After three rounds, stop and list what is left for the
    user.
12. Reply on each thread with what was done, and resolve the fixed ones. Run crucible in full again only when the user
    asks, or when a fix changed the design rather than the code the finding named.

## Code-owner review

13. Mark the PR ready (`gh pr ready`) and request review from the code owners (`.github/CODEOWNERS`) of the changed
    files, excluding the author. If the author is the only owner of every changed file, skip to 15.
14. Iterate on review comments until each is fixed or dismissed. Do not accept them blindly; discuss with the reviewer
    when you disagree. If they led to major changes, push them, and with crucible check them as in 11.
15. The PR is ready to merge: the user merges it. With crucible, report the merge risk, what was fixed or kept, and
    anything the user or a reviewer found that crucible did not, so the user can decide whether it deserves a
    reviewer rule.

## Close out

When the user says the PR is merged, in this session or by starting `/drive` again:

16. Check with `gh pr view` that every PR of the ticket is merged; otherwise say which is not, and stop.
17. Close out the ticket as the repo's instructions (CLAUDE.md, AGENTS.md) describe. A GitHub issue closes itself
    through `Fixes #<n>`: check it did, and close it if not. When the instructions describe nothing for a Jira
    ticket, leave it and tell the user.
18. Leave the worktree with ExitWorktree (`keep`), then remove each of the ticket's worktrees with `git worktree remove`
    and delete their local branches. Never remove a worktree with uncommitted or unpushed work: list it for the user.
