---
name: land
allowed-tools: Bash(git status:*), Bash(git diff:*), Bash(git branch:*), Bash(git switch:*), Bash(git add:*), Bash(git commit:*), Bash(git push:*), Bash(git pull:*), Bash(git fetch:*), Bash(git rebase:*), Bash(git log:*), Bash(git show:*), Bash(git checkout -- :*), Bash(git worktree:*), Bash(git symbolic-ref:*), Bash(gh pr create:*), Bash(gh pr merge:*), Bash(gh pr view:*), Bash(gh repo view:*), Bash(grep:*), ExitWorktree
description: Commit, push, open a PR, squash-merge it, then return to an updated main checkout. This is what David means by "ship" or "ship it"; use it instead of the built-in /ship
---

## Context

- Git status: !`git status`
- Diff (staged + unstaged): !`git diff HEAD`
- Current branch: !`git branch --show-current`
- Default branch: !`git symbolic-ref --short refs/remotes/origin/HEAD`
- Worktrees: !`git worktree list`

## Your task

Take the work on this branch all the way to a merged, cleaned-up state.

If the arguments name a PR (a number or URL, usually a worker's PR), land that PR with these bullets instead of the numbered steps:

- `gh pr view <n> --json state,mergeable,headRefName,isDraft`: it must be open, not a draft, and mergeable. If it conflicts or is behind, stop and report: its worker merges `origin/<default>` into the branch (never rebase a reviewed branch).
- `gh pr merge <n> --squash` (never `--delete-branch`), then confirm with `gh pr view <n>` that it is `MERGED`.
- If a worktree holds the PR's branch (`git worktree list`), `git worktree remove <path>` and `git branch -D <branch>`. Delete the branch only when its tip matches `gh pr view <n> --json headRefOid`; otherwise it holds a commit that was never pushed, so stop and report it.
- In the main checkout, `git pull --ff-only`. Report the PR URL and the new tip.

1. Scan the diff for secrets (`sk-`, `ghp_`, `gho_`, `AKIA`, `Bearer`, passwords, private hostnames/IPs, SSH keys, `.env` contents). If anything matches, stop and report it instead of committing. Take extra care when `gh repo view --json visibility` says the repo is public.
2. If on the default branch or a detached HEAD, create a feature branch first.
3. Commit any uncommitted changes. Follow the repo's own commit-message conventions when its instructions define them; otherwise use a concise, lowercase, imperative subject.
4. `git fetch origin` and rebase onto the fresh default-branch tip, unless the branch has already been pushed and reviewed (then ask David first).
5. Push the branch under its own name: `git push -u origin HEAD`.
6. Open the PR with `gh pr create`, using the commit subject as the title and a body that summarizes the change.
7. Squash-merge with `gh pr merge --squash`. Never pass `--delete-branch`: from a worktree it fails trying to check out the default branch, which the main worktree holds. GitHub's auto-delete removes the remote branch.
8. Return the session to an up-to-date main checkout:
   - Agents without `ExitWorktree` (Codex, pi) skip the next three bullets: change to the main working tree (first entry of `git worktree list`) and continue from there.
   - If this session created the worktree (EnterWorktree), confirm with `gh pr view` that the PR is `MERGED` and the tree is clean. Then call `ExitWorktree` with action `remove` and `discard_changes: true`. Squash merges look unmerged by ancestry, so the first attempt without it is refused.
   - If the session entered an existing worktree with `EnterWorktree` `path`, call `ExitWorktree` with action `keep` (it won't remove a worktree it didn't create).
   - If `ExitWorktree` says there is no active `EnterWorktree` session, it changed nothing: the worktree came from `git worktree add`, a subagent or an earlier run of a resumed session. Continue with the next step.
   - Otherwise switch the session to the main working tree (first entry of `git worktree list`).
   - Check `git worktree list`. If the worktree is still there, finish with `git worktree remove <path> && git branch -D <local-branch>`.
   - In the main checkout, `git switch <default> && git pull --ff-only`.
9. Report the PR URL and confirm the main checkout is at the merged tip.
