#!/usr/bin/env bash
# ABOUTME: PreToolUse(Bash) hook: denies pushes to main/master and
# ABOUTME: `gh pr merge --delete-branch`, keeping every change on the PR flow.
#
# Two pushes to main stay allowed: the first push to a remote with no branches
# yet (there is nothing to open a PR against), and any push from a repo opted
# out with `git config pr-flow.directPush true`, for repos written by tools
# rather than reviewed. The opt-out is per clone.
set -uo pipefail
# Commands are split into words below; never glob-expand them.
set -f

INPUT=$(cat)
CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')
CWD=$(printf '%s' "$INPUT" | jq -r '.cwd // empty')
# Relative `git -C` paths and the current-branch lookup resolve from here.
[ -n "$CWD" ] && cd "$CWD" 2>/dev/null || true

deny() {
	jq -nc --arg r "$1" \
		'{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
	exit 0
}

is_protected() { case "$1" in main | master) return 0 ;; *) return 1 ;; esac; }

# True when a push to main from repo $1 to remote $2 is one of the exceptions.
direct_push_allowed() {
	local dir="$1" remote="${2:-origin}"
	[ "$(git -C "$dir" config --bool pr-flow.directPush 2>/dev/null)" = true ] && return 0
	# An empty remote has no branch to open a PR against. ls-remote exits 2
	# only when the remote answered with no refs at all; errors exit 128.
	git -C "$dir" ls-remote --exit-code "$remote" >/dev/null 2>&1
	[ $? -eq 2 ]
}

# Tokens arrive unexpanded, so a leading ~ is resolved here.
expand_home() {
	# shellcheck disable=SC2088  # matching a literal ~ is the point
	case "$1" in
	"~") printf '%s' "$HOME" ;;
	"~/"*) printf '%s' "$HOME/${1#"~/"}" ;;
	*) printf '%s' "$1" ;;
	esac
}

# Checks one simple command (no ;, &&, ||, |) for a forbidden git push or merge.
# A `cd` changes the directory later segments' branch lookups resolve from.
check_segment() {
	# shellcheck disable=SC2086  # word splitting into tokens is the point
	set -- $1
	# Drop leading VAR=value assignments and `command`, `env` and `exec`: the
	# git or gh command behind them runs just the same.
	while [ $# -gt 0 ]; do
		case "$1" in
		command | env | exec) shift ;;
		[A-Za-z_]*=*) shift ;;
		*) break ;;
		esac
	done
	[ $# -gt 0 ] || return 0

	case "${1##*/}" in
	cd)
		local target
		target=$(expand_home "${2:-~}")
		# A relative cd from an unknown directory lands somewhere unknown too.
		[ "$cwd_unknown" = 1 ] && [[ "$target" != /* ]] && return 0
		# The hook runs before the command, so a directory that an earlier
		# segment creates (git worktree add, gh repo clone) doesn't exist yet.
		if cd "$target" 2>/dev/null; then cwd_unknown=0; else cwd_unknown=1; fi
		return 0
		;;
	gh)
		[ "${2:-}" = pr ] && [ "${3:-}" = merge ] || return 0
		shift 3
		for tok in "$@"; do
			case "$tok" in
			--delete-branch | -d | --delete-branch=true)
				deny "Don't pass --delete-branch to gh pr merge: gh can then remove another worktree that holds the branch, even another session's. GitHub auto-deletes the remote branch; /land removes the local worktree and branch."
				;;
			esac
		done
		return 0
		;;
	git) shift ;;
	*) return 0 ;;
	esac

	# git's global options before the subcommand; -C retargets the repo.
	local dir=.
	while [ $# -gt 0 ]; do
		# -C and -c take a value; without one git only prints an error.
		[[ "$1" == -[Cc] && $# -lt 2 ]] && return 0
		case "$1" in
		-C) dir=$(expand_home "$2"); shift 2 ;;
		-c) shift 2 ;;
		-*) shift ;;
		*) break ;;
		esac
	done
	[ "${1:-}" = push ] || return 0
	shift

	# Positional args: the remote, then refspecs. Options are skipped, and any
	# option that deletes or mirrors refs is out of scope here.
	local positional=() tok dst
	for tok in "$@"; do
		case "$tok" in -*) ;; *) positional+=("$tok") ;; esac
	done

	# In a directory that doesn't exist yet the current branch is unknown, so
	# only an explicit main/master refspec is denied there.
	local current=
	if [ "$cwd_unknown" = 0 ] || [[ "$dir" == /* ]]; then
		current=$(git -C "$dir" branch --show-current 2>/dev/null)
	fi
	if [ "${#positional[@]}" -le 1 ]; then
		# No refspec: push.default=simple pushes the current branch.
		is_protected "$current" && ! direct_push_allowed "$dir" "${positional[0]:-}" &&
			deny "Direct push of $current is blocked: every change goes through a PR. Push a feature branch instead."
		return 0
	fi
	for tok in "${positional[@]:1}"; do
		dst="${tok#+}"
		dst="${dst##*:}"
		dst="${dst#refs/heads/}"
		[ "$dst" = HEAD ] && dst="$current"
		is_protected "$dst" && ! direct_push_allowed "$dir" "${positional[0]}" &&
			deny "Direct push to $dst is blocked: every change goes through a PR. Push a feature branch instead."
	done
	return 0
}

# Set to 1 by a cd into a directory that doesn't exist when the hook runs.
cwd_unknown=0

# Split compound commands into simple ones; quoting is not parsed, which errs
# on the side of checking more segments, never fewer.
while IFS= read -r seg; do
	check_segment "$seg"
done < <(printf '%s\n' "$CMD" | awk '{ gsub(/&&|\|\||[;|&]/, "\n"); print }')
exit 0
