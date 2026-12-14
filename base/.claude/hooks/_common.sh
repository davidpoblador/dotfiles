# shellcheck shell=bash
# ABOUTME: Helpers for worktree-sweep (logging, git checks).
# ABOUTME: Sourced, not executed.
#
# Conventions:
#   - All helpers take $repo (the main repo root) as the first arg explicitly,
#     so callers control the target rather than relying on cwd.
#   - Helpers depend on the caller having defined log() and $OUT, both set up
#     by setup_logging. We rely on bash dynamic scoping for that, which keeps
#     each helper signature small and readable.
#
# Environment variables read:
#   HOOK_DEBUG=1            — mirror log() and chatty subcommand output to
#                              the tty. Off by default so hook narration
#                              stays in the logfile and doesn't bleed into
#                              the Claude TUI of the running session that
#                              triggered the hook.
#   HOOK_DRY_RUN=1          — log destructive operations as "[dry-run] would ..."
#                              instead of executing them:
#                                  HOOK_DRY_RUN=1 worktree-sweep
#   HOOK_LOG_MAX_BYTES=N    — rotate today's log when it exceeds N bytes
#                              (default 5 MiB). Rotated files keep the
#                              "worktree-hooks-*.log" name so the existing
#                              age-based cleanup picks them up.

# Initialize logging state. Defines:
#   $LOGFILE    — daily log under /tmp; appended to in addition to stdout
#   $TARGET_TTY — the terminal, for the HOOK_DEBUG mirror below
#   $OUT        — $TARGET_TTY when HOOK_DEBUG=1, else /dev/null (used to
#                 silence chatty subcommands while still capturing failures
#                 via log())
#   log()       — appends "$timestamp $tag $msg" to LOGFILE; also mirrors to
#                 $TARGET_TTY when HOOK_DEBUG=1
# $1: tag string included in every log line (e.g. "[create]" / "[remove]")
setup_logging() {
	# Promoted to a global so log() can read it after setup_logging returns
	# (bash has no closures — function bodies look up vars at call time).
	LOG_TAG="$1"
	LOGFILE="/tmp/worktree-hooks-$(date '+%Y-%m-%d').log"
	rotate_log_if_oversized "$LOGFILE" "${HOOK_LOG_MAX_BYTES:-5242880}"
	TARGET_TTY="/dev/tty"
	DRY_RUN="${HOOK_DRY_RUN:-0}"
	# Defined here, called from caller scope after we return — invisible to
	# static analysis, hence the disables for "unreachable" / "unused".
	# Default to logfile-only: Claude Code's hook contract is stdin=payload,
	# stdout=protocol, stderr=surfaced — writing to /dev/tty bypasses that
	# and bleeds into the running session's TUI. HOOK_DEBUG=1 opts back in.
	if [ "${HOOK_DEBUG:-0}" = "1" ]; then
		OUT="$TARGET_TTY"
		# shellcheck disable=SC2317,SC2329
		log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $LOG_TAG $*" | tee -a "$LOGFILE" >"$TARGET_TTY" 2>/dev/null || true; }
	else
		OUT=/dev/null
		# shellcheck disable=SC2317,SC2329
		log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $LOG_TAG $*" >> "$LOGFILE"; }
	fi
}

# True when HOOK_DRY_RUN=1. Used by destructive helpers to short-circuit.
is_dry_run() { [ "${DRY_RUN:-0}" = "1" ]; }

# Rename $logfile out of the way if it's larger than $max_bytes, so today's
# log starts fresh. Rotated files keep the "worktree-hooks-*.log" pattern
# (suffix is the current HHMMSS) so the daily age-based cleanup catches them.
# Silent on the no-op path; uses BSD stat first, falls back to GNU.
# $1: logfile path  $2: max bytes
rotate_log_if_oversized() {
	local logfile="$1" max_bytes="$2" size
	[ -f "$logfile" ] || return 0
	size=$(stat -f %z "$logfile" 2>/dev/null || stat -c %s "$logfile" 2>/dev/null || echo 0)
	if [ "$size" -gt "$max_bytes" ]; then
		mv "$logfile" "${logfile%.log}-$(date +%H%M%S).log" 2>/dev/null || true
	fi
}


# Print every registered worktree as "<path>\t<branch>", one per line, with the
# branch stripped of its refs/heads/ prefix (empty for detached/bare entries).
# Authoritative via `git worktree list --porcelain`, so namespaced worktree
# paths (e.g. .claude/worktrees/dig/<slug>) survive intact where a basename or
# fixed-depth glob would mangle them.
# $1: repo root
list_worktrees() {
	local repo="$1"
	git -C "$repo" worktree list --porcelain 2>/dev/null | awk '
		/^worktree / { if (wt != "") print wt "\t" b; wt = substr($0, 10); b = "" }
		/^branch /   { b = substr($0, 8); sub(/^refs\/heads\//, "", b) }
		END          { if (wt != "") print wt "\t" b }
	'
}

# Print the repo's default branch name (no refs/ prefix).
# Prefers origin/HEAD's symbolic ref, falls back to local main, then master.
# Empty output means no default branch could be determined.
# $1: repo root
detect_default_branch() {
	local repo="$1" branch
	branch=$(git -C "$repo" symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@') || true
	if [ -z "$branch" ]; then
		if git -C "$repo" show-ref --verify --quiet refs/heads/main 2>/dev/null; then
			branch="main"
		elif git -C "$repo" show-ref --verify --quiet refs/heads/master 2>/dev/null; then
			branch="master"
		fi
	fi
	echo "$branch"
}


# Print the unix timestamp of the oldest reflog entry for $branch — i.e. the
# moment the branch was first written. Returns 0 if reflog is empty/missing.
#
# WHY NOT %ct: %ct is the *commit* timestamp at the branch tip, which has no
# relation to when the branch ref itself was created. A worktree branched off
# a 3-day-old main commit would falsely appear "3 days old" to age checks.
# %gd with --date=unix gives the reflog entry's own time as `branch@{<ts>}`.
# $1: repo root  $2: branch name (no refs/heads/ prefix)
branch_created_at() {
	local repo="$1" branch="$2" ts
	ts=$(git -C "$repo" reflog show --date=unix --format='%gd' "$branch" 2>/dev/null \
		| tail -1 | sed -E 's/.*@\{([0-9]+)\}/\1/')
	echo "${ts:-0}"
}

# Run gh against $repo's remote configuration, regardless of cwd. Setting
# GIT_DIR makes gh resolve owner/repo from the repo's git config rather than
# its cwd, so it works correctly across forks, renames, and different orgs.
# $1: repo root  $@: gh args (e.g. pr list --head ... --state merged)
project_gh() {
	local repo="$1"; shift
	GIT_DIR="$repo/.git" gh "$@"
}

# Print the count of commits in $branch not yet reachable from $base. Returns
# 0 if either ref is missing/empty, so callers can use the result directly in
# numeric comparisons without extra guards.
# $1: repo root  $2: base ref  $3: branch name
unique_commits_against() {
	local repo="$1" base="$2" branch="$3"
	git -C "$repo" rev-list --count "$base".."$branch" 2>/dev/null || echo 0
}

# Returns 0 (true) if merged PR $pr, whose head commit was $oid, contains
# commit $tip: $tip is $oid itself or an ancestor of it, so nothing reachable
# from $tip is missing from what was merged. If $oid isn't in the local object
# store, fetch the PR's head ref (GitHub keeps refs/pull/<n>/head after the
# branch is deleted). Returns 1 on any failure, so unverifiable means "keep".
# $1: repo root  $2: local tip commit  $3: PR number  $4: PR head commit
tip_in_pr_head() {
	local repo="$1" tip="$2" pr="$3" oid="$4"
	[[ $pr =~ ^[0-9]+$ ]] && [[ $oid =~ ^[0-9a-f]{40}$ ]] || return 1
	[ "$tip" = "$oid" ] && return 0
	if ! git -C "$repo" cat-file -e "$oid^{commit}" 2>/dev/null; then
		git -C "$repo" fetch --quiet origin "refs/pull/$pr/head" >"$OUT" 2>&1 || return 1
		git -C "$repo" cat-file -e "$oid^{commit}" 2>/dev/null || return 1
	fi
	git -C "$repo" merge-base --is-ancestor "$tip" "$oid" 2>/dev/null
}

# Print the number of a merged PR that contains $branch's local tip, or empty
# if none. Squash merges produce different commit SHAs, so a "0 unique
# commits" check alone can miss merged work — this is the secondary check.
#
# The PR head normally matches the local branch name. Branches pushed under a
# name without the worktree tool's "worktree-" prefix are matched too. A name
# match alone proves nothing: a branch name can be reused (a resumed dig gets
# a new worktree with the old name) and carry unpushed work the merged PR
# never saw. So a PR only counts when its head commit (headRefOid) is the
# local tip or descends from it; see tip_in_pr_head.
# $1: repo root  $2: branch name
merged_pr_for_branch() {
	local repo="$1" branch="$2" tip head pr oid
	tip=$(git -C "$repo" rev-parse --verify --quiet "refs/heads/$branch^{commit}" 2>/dev/null) || return 0
	for head in "$branch" "${branch#worktree-}"; do
		while read -r pr oid; do
			if tip_in_pr_head "$repo" "$tip" "$pr" "$oid"; then
				echo "$pr"
				return 0
			fi
		done < <(project_gh "$repo" pr list --head "$head" --state merged --json number,headRefOid \
			--jq '.[] | "\(.number) \(.headRefOid)"' 2>/dev/null || true)
		[ "$branch" = "${branch#worktree-}" ] && break
	done
	# Always succeed: callers run under `set -e` and use this in bare
	# assignments, relying on the empty-string output (not the exit code).
	return 0
}

# Returns 0 (true) if $branch's work is already in $base — squash-merged or
# rebased — and 1 if any of it is genuinely unique to $branch, or on command
# failure (conservative: prefer "not merged" on uncertainty).
#
# Two checks, both remote-agnostic so the hooks can detect merged work without
# GitHub:
#
#   1. `git cherry $base $branch` matches commits one-by-one by patch-id,
#      prefixing the missing ones with "+". This catches rebase merges and the
#      squash of a *single* commit. But a squash of N commits collapses them
#      into one union-diff commit on $base, so no individual patch-id matches
#      and every branch commit shows as "+".
#
#   2. For that multi-commit squash, compare the patch-id of the branch's whole
#      diff (merge-base..branch) against each commit added to $base since the
#      branch diverged. The squash commit carries exactly that union diff, so
#      its patch-id matches. patch-id ignores line offsets, so $base advancing
#      underneath the branch doesn't defeat it.
# $1: repo root  $2: base ref  $3: branch name
branch_is_squash_merged_into() {
	local repo="$1" base="$2" branch="$3" out mb branch_pid c cpid
	out=$(git -C "$repo" cherry "$base" "$branch" 2>/dev/null) || return 1
	grep -q '^+ ' <<< "$out" || return 0

	mb=$(git -C "$repo" merge-base "$base" "$branch" 2>/dev/null) || return 1
	branch_pid=$(git -C "$repo" diff "$mb" "$branch" 2>/dev/null | git -C "$repo" patch-id --stable 2>/dev/null | awk '{print $1}')
	[ -n "$branch_pid" ] || return 1
	for c in $(git -C "$repo" rev-list -n 100 "$base" "^$mb" 2>/dev/null); do
		cpid=$(git -C "$repo" show "$c" 2>/dev/null | git -C "$repo" patch-id --stable 2>/dev/null | awk '{print $1}')
		[ "$cpid" = "$branch_pid" ] && return 0
	done
	return 1
}

# Best-effort removal of a worktree directory and its branch.
#   1. Pre-delete heavy untracked dirs (.venv, node_modules) so `git worktree
#      remove --force` doesn't trip over them.
#   2. Run `git worktree remove --force`; on failure, prune git's bookkeeping
#      and warn — but leave the directory alone. Matches Claude Code 2.1.147's
#      built-in cleanup behavior, which dropped the rm -rf fallback to avoid
#      destroying gitignored or in-progress files when remove fails for an
#      unexpected reason.
#   3. Delete the local branch if it still exists.
#   4. Clear core.worktree if it pointed at the removed dir (an old git bug
#      could leave that pointer dangling).
# $1: repo root  $2: worktree dir (with or without trailing slash)
# $3: branch name (no refs/heads/ prefix)
remove_worktree_branch() {
	local repo="$1" wt_dir="$2" branch="$3" configured
	if is_dry_run; then
		log "[dry-run] would rm -rf $wt_dir/{.venv,node_modules} and remove worktree $wt_dir"
		log "[dry-run] would delete branch $branch (if present)"
		return 0
	fi
	rm -rf "$wt_dir/.venv" "$wt_dir/node_modules"
	git -C "$repo" worktree remove --force "$wt_dir" >"$OUT" 2>&1 || {
		log "⚠ git worktree remove --force failed for $wt_dir; leaving directory in place"
		git -C "$repo" worktree prune >"$OUT" 2>&1 || true
	}
	if git -C "$repo" show-ref --verify --quiet "refs/heads/$branch" 2>/dev/null; then
		git -C "$repo" branch -D "$branch" >"$OUT" 2>&1 || true
	fi
	configured=$(git -C "$repo" config core.worktree 2>/dev/null || true)
	if [ "$configured" = "$wt_dir" ] || [ "$configured" = "${wt_dir%/}" ]; then
		git -C "$repo" config --unset core.worktree >"$OUT" 2>&1 || true
		log "✓ Cleared stale core.worktree for $(basename "$wt_dir")"
	fi
}


# Print the lock state of worktree $wt_dir: "none", "live" (locked by a
# Claude process that is still running), "stale" (locked by a Claude process
# that has exited) or "other" (locked for any other reason, never touched).
# Claude Code writes the reason as "claude <kind> <name> (pid N start <date>)"
# with the start time in UTC; matching that start time, not just the pid,
# keeps a recycled pid from passing for the original process.
# $1: repo root  $2: worktree directory
worktree_lock_state() {
	local repo="$1" wt_dir="${2%/}" reason pid start running
	reason=$(git -C "$repo" worktree list --porcelain 2>/dev/null | awk -v wt="$wt_dir" '
		/^worktree / { cur = substr($0, 10) }
		/^locked/    { if (cur == wt) { print (length($0) > 7 ? substr($0, 8) : "-"); exit } }
	')
	if [ -z "$reason" ]; then
		echo none
		return 0
	fi
	pid=$(sed -nE 's/^claude [a-z]+ .*\(pid ([0-9]+) start (.*)\)$/\1/p' <<< "$reason")
	start=$(sed -nE 's/^claude [a-z]+ .*\(pid ([0-9]+) start (.*)\)$/\2/p' <<< "$reason" | tr -s ' ')
	if [ -z "$pid" ]; then
		echo other
		return 0
	fi
	running=$(TZ=UTC ps -o lstart= -p "$pid" 2>/dev/null | tr -s ' ' | sed 's/^ //; s/ $//')
	if [ -n "$running" ] && [ "$running" = "$start" ]; then
		echo live
	else
		echo stale
	fi
}

# Returns 0 (true) if any live Claude session has its cwd inside $wt_dir.
# Reads ~/.claude/sessions/<PID>.json files (Claude writes one per running
# session) and verifies the PID is alive — stale files survive crashes, so the
# liveness check is required.
#
# $1: worktree directory
worktree_has_active_session() {
	local wt_dir="${1%/}" sessions_dir="$HOME/.claude/sessions"
	local f cwd pid
	[ -d "$sessions_dir" ] || return 1
	for f in "$sessions_dir"/*.json; do
		[ -f "$f" ] || continue
		IFS='|' read -r cwd pid < <(jq -r '"\(.cwd // "")|\(.pid // "")"' "$f" 2>/dev/null) || continue
		[ -n "$cwd" ] && [ -n "$pid" ] || continue
		case "$cwd" in
			"$wt_dir"|"$wt_dir"/*) ;;
			*) continue ;;
		esac
		kill -0 "$pid" 2>/dev/null && return 0
	done
	return 1
}

# Iterate over $repo/.claude/worktrees/* and remove any that are stale.
# A worktree is stale when:
#   - its work is already in $base_ref (squash/rebase merged) or a merged PR
#     contains its local tip (catches merged worktrees whose remote branch
#     lingers, or that pushed under a de-prefixed head), OR
#   - its branch had an upstream, the remote branch is now gone, and its
#     commits are in $base_ref or a merged PR contains its local tip, OR
#   - it was never pushed, has no unique commits beyond $base_ref, and was
#     created more than 24 hours ago.
# Worktrees with unpushed, unmerged unique commits, uncommitted or untracked
# changes, a live Claude session in them, or a lock held by a running process
# are always preserved. A lock left by an exited Claude process is released.
#
# $1 repo            — repo root
# $2 base_ref        — ref the unique-commit count is measured against,
#                      typically origin/<default>
clean_stale_worktrees() {
	local repo="$1" base_ref="$2"
	local dir="$repo/.claude/worktrees"
	[ -d "$dir" ] || return 0
	git -C "$repo" fetch origin --prune >"$OUT" 2>&1 || true

	local stale_dir stale_name stale_branch upstream has_upstream should_clean reason
	local merged_pr wt_created age_hours unique_commits lock_state
	local removed=0 kept=0 scanned=0
	# Enumerate worktrees authoritatively from git rather than globbing a fixed
	# depth, so namespaced worktrees (.claude/worktrees/dig/<slug>) are visible
	# and their real branch (with slashes) comes straight from git.
	while IFS=$'\t' read -r stale_dir stale_branch; do
		case "$stale_dir" in
			"$dir"/*) ;;
			*) continue ;;
		esac
		[ -d "$stale_dir" ] || continue
		stale_name="${stale_dir#"$dir"/}"
		scanned=$((scanned + 1))

		# A branch made with `git worktree add -b <name> origin/<default>`
		# inherits origin/<default> as its upstream via branch.autoSetupMerge
		# (on by default). That is NOT evidence the branch was ever pushed —
		# so only count an upstream that points at the branch's own remote ref.
		# A push without the "worktree-" prefix (worktree-foo to origin/foo)
		# counts too. Otherwise a fresh,
		# never-pushed worktree takes the "pushed then remote gone" path, looks
		# squash-merged (no unique commits vs base), and gets deleted mid-run.
		upstream=$(git -C "$repo" for-each-ref --format='%(upstream)' "refs/heads/$stale_branch" 2>/dev/null)
		if [ "$upstream" = "refs/remotes/origin/$stale_branch" ] \
			|| [ "$upstream" = "refs/remotes/origin/${stale_branch#worktree-}" ]; then
			has_upstream="$upstream"
		else
			has_upstream=""
		fi
		should_clean=false
		reason=""

		# A detached HEAD (a worker that checked out a commit, not a branch)
		# has nothing to push or merge: it is done once its HEAD is already in
		# $base_ref and it is a day old. The checks before removal still keep
		# it for a live session, a lock or uncommitted changes.
		if [ -z "$stale_branch" ]; then
			wt_created=$(branch_created_at "$stale_dir" HEAD)
			age_hours=$(( ($(date +%s) - wt_created) / 3600 ))
			if [ "$wt_created" -le 0 ]; then
				log "⏭ Keeping detached worktree: $stale_name (unknown creation time)"
			elif [ "$age_hours" -ge 24 ]; then
				if git -C "$repo" merge-base --is-ancestor "$(git -C "$stale_dir" rev-parse HEAD)" "$base_ref" 2>/dev/null; then
					should_clean=true
					reason="detached at a commit already in $base_ref, ${age_hours}h old"
				else
					log "⏭ Keeping detached worktree: $stale_name (HEAD has commits not in $base_ref)"
				fi
			fi
		fi

		# Primary check, mirroring the targeted remove path: if the branch's
		# work is already in $base_ref (squash/rebase merged) or a merged PR
		# contains its local tip, it's safe to clean regardless of
		# upstream/remote state. This
		# catches merged worktrees that linger because their remote branch was
		# never deleted, or because they pushed under a de-prefixed head, so the
		# upstream/age heuristics below never opened the gate. Guard on
		# unique_commits>0: branch_is_squash_merged_into reports a zero-commit
		# branch as merged (empty `git cherry`), which would sweep a fresh
		# worktree that has no work yet.
		unique_commits=0
		[ -n "$stale_branch" ] && unique_commits=$(unique_commits_against "$repo" "$base_ref" "$stale_branch")
		if [ "$unique_commits" -gt 0 ]; then
			if branch_is_squash_merged_into "$repo" "$base_ref" "$stale_branch"; then
				should_clean=true
				reason="all commits already in $base_ref (squash/rebase merged)"
			else
				merged_pr=$(merged_pr_for_branch "$repo" "$stale_branch")
				if [ -n "$merged_pr" ]; then
					should_clean=true
					reason="PR #$merged_pr merged"
				fi
			fi
		fi

		# Fallback heuristics, only when the merge check above didn't already
		# decide. These guard never-pushed local work from being swept.
		if [ "$should_clean" != true ] && [ -n "$has_upstream" ]; then
			# Pushed at some point. If the remote branch is gone, the work is
			# very likely merged. Verify in this order:
			#   1. git cherry — portable, catches squash/rebase merges
			#   2. gh pr list — GitHub-only, a merged PR whose head contains
			#      the local tip
			# A remote branch deleted without merging is never enough on its own.
			if ! git -C "$repo" show-ref --verify --quiet "refs/remotes/origin/$stale_branch" 2>/dev/null; then
				if branch_is_squash_merged_into "$repo" "$base_ref" "$stale_branch"; then
					should_clean=true
					reason="remote branch gone, all commits already in $base_ref"
				else
					merged_pr=$(merged_pr_for_branch "$repo" "$stale_branch")
					if [ -n "$merged_pr" ]; then
						should_clean=true
						reason="remote branch gone, PR #$merged_pr merged"
					else
						log "⏭ Keeping worktree: $stale_name (remote branch gone but no merge evidence)"
					fi
				fi
			fi
		elif [ "$should_clean" != true ] && [ -n "$stale_branch" ]; then
			# Never pushed. Only clean if it's old AND has no unique commits,
			# so we never silently throw away in-progress local work. A 0
			# timestamp means the creation time is unknown (no reflog); treat
			# that as too-young-to-clean rather than infinitely old, so missing
			# data never lets us delete a worktree.
			wt_created=$(branch_created_at "$repo" "$stale_branch")
			age_hours=$(( ($(date +%s) - wt_created) / 3600 ))
			if [ "$wt_created" -le 0 ]; then
				log "⏭ Keeping stale worktree: $stale_name (unknown creation time)"
			elif [ "$age_hours" -ge 24 ]; then
				if [ "$unique_commits" -eq 0 ]; then
					should_clean=true
					reason="no upstream, no unique commits, ${age_hours}h old"
				else
					log "⏭ Keeping stale worktree: $stale_name (${age_hours}h old but has $unique_commits unpushed commit(s))"
				fi
			fi
		fi

		if [ "$should_clean" = true ]; then
			lock_state=$(worktree_lock_state "$repo" "$stale_dir")
			if worktree_has_active_session "$stale_dir"; then
				log "⏭ Keeping worktree: $stale_name (live Claude session in this dir)"
				kept=$((kept + 1))
			elif [ "$lock_state" = "live" ]; then
				log "⏭ Keeping worktree: $stale_name (locked by a running Claude process)"
				kept=$((kept + 1))
			elif [ "$lock_state" = "other" ]; then
				log "⏭ Keeping worktree: $stale_name (locked, not by Claude)"
				kept=$((kept + 1))
			elif [ -n "$(git -C "$stale_dir" status --porcelain 2>/dev/null)" ]; then
				log "⏭ Keeping worktree: $stale_name (uncommitted or untracked changes)"
				kept=$((kept + 1))
			else
				log "→ Cleaning stale worktree: $stale_name ($reason)"
				if [ "$lock_state" = "stale" ]; then
					if is_dry_run; then
						log "[dry-run] would unlock $stale_name (its Claude process has exited)"
					else
						git -C "$repo" worktree unlock "$stale_dir" >"$OUT" 2>&1 || true
					fi
				fi
				remove_worktree_branch "$repo" "$stale_dir" "$stale_branch"
				removed=$((removed + 1))
			fi
		else
			kept=$((kept + 1))
		fi
	done < <(list_worktrees "$repo")
	if [ "$scanned" -gt 0 ]; then
		log "✓ Cleanup loop: scanned $scanned, removed $removed, kept $kept"
	fi
}
