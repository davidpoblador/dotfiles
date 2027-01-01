#!/usr/bin/env bash
# ABOUTME: PreToolUse(Bash) hook: denies pushes to main/master and
# ABOUTME: `gh pr merge --delete-branch`, keeping every change on the PR flow.
#
# Two pushes to main stay allowed: the first push to a remote with no branches
# yet (there is nothing to open a PR against), and, in a repo whose main holds
# an `.experiment` file (see Experiments in the global AGENTS.md), one exact
# command: `git push origin HEAD:main`, run on its own.
set -uo pipefail
# Commands are split into words below; never glob-expand them.
set -f

INPUT=$(cat)
CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')
CWD=$(printf '%s' "$INPUT" | jq -r '.cwd // empty')
# Relative `git -C` paths and the current-branch lookup resolve from here.
[ -n "$CWD" ] && cd "$CWD" >/dev/null 2>&1 || true

deny() {
	jq -nc --arg r "$1" \
		'{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
	exit 0
}

is_protected() { case "$1" in main | master) return 0 ;; *) return 1 ;; esac; }

# True when the push from repo $1 to remote $2 is the first one. ls-remote exits
# 2 only when the remote answered with no refs at all; errors exit 128.
remote_is_empty() {
	git -C "$1" ls-remote --exit-code "${2:-origin}" >/dev/null 2>&1
	[ $? -eq 2 ]
}

deny_main_push() {
	deny "Direct push to $1 is blocked: every change goes through a PR. Push a feature branch instead. Only in an experiment (.experiment on the remote's $1, which only David decides) is there an exception, and then only as a command of its own: git push origin HEAD:$1"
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

# Allows the one direct push that experiments use. It has to be the whole
# command, with plain paths, so that there is no doubt which repo it pushes:
# [cd <path> &&] git [-C <path>] push [-q|-u] origin HEAD:main [2>&1]
# Anything else, force pushes included, falls through to the checks below.
allow_experiment_push() {
	local path='[A-Za-z0-9_./~][A-Za-z0-9_./~+@-]*' dir=. branch url
	local form="^(cd ($path) && )?git (-C ($path) )?push ((-q|-u|--quiet|--set-upstream) )*origin HEAD:(main|master)( 2>&1)?\$"
	[[ "$CMD" =~ $form ]] || return 0
	branch="${BASH_REMATCH[7]}"
	dir=$(expand_home "${BASH_REMATCH[4]:-.}")
	if [ -n "${BASH_REMATCH[2]}" ]; then
		cd "$(expand_home "${BASH_REMATCH[2]}")" >/dev/null 2>&1 || return 0
	fi
	# A second URL, or a separate one for pushes, would send the commits to a
	# repo that wasn't checked.
	url=$(git -C "$dir" remote get-url --all origin 2>/dev/null) || return 0
	[[ "$url" == *$'\n'* ]] && return 0
	[ "$(git -C "$dir" remote get-url --push --all origin 2>/dev/null)" = "$url" ] || return 0
	# Read the file from the remote's branch as it is now: a local copy can
	# predate the promotion, and a feature branch could grant itself the mode.
	git -C "$dir" fetch --quiet --no-tags origin "refs/heads/$branch" >/dev/null 2>&1 || return 0
	git -C "$dir" cat-file -e FETCH_HEAD:.experiment 2>/dev/null && exit 0
	return 0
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
		if cd "$target" >/dev/null 2>&1; then cwd_unknown=0; else cwd_unknown=1; fi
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
		case "$tok" in \"*\" | \'*\') tok="${tok:1:${#tok}-2}" ;; esac
		case "$tok" in -* | *[\<\>]*) ;; *) positional+=("$tok") ;; esac
	done

	# In a directory that doesn't exist yet the current branch is unknown, so
	# only an explicit main/master refspec is denied there.
	local current=
	if [ "$cwd_unknown" = 0 ] || [[ "$dir" == /* ]]; then
		current=$(git -C "$dir" branch --show-current 2>/dev/null)
	fi
	if [ "${#positional[@]}" -le 1 ]; then
		# No refspec: push.default=simple pushes the current branch.
		is_protected "$current" && ! remote_is_empty "$dir" "${positional[0]:-}" && deny_main_push "$current"
		return 0
	fi
	for tok in "${positional[@]:1}"; do
		dst="${tok#+}"
		dst="${dst##*:}"
		dst="${dst#refs/heads/}"
		[ "$dst" = HEAD ] && dst="$current"
		is_protected "$dst" && ! remote_is_empty "$dir" "${positional[0]}" && deny_main_push "$dst"
	done
	return 0
}

# Set to 1 by a cd into a directory that doesn't exist when the hook runs.
cwd_unknown=0

allow_experiment_push

# Split compound commands into simple ones; quoting is not parsed, which errs
# on the side of checking more segments, never fewer. 2>&1 goes first, because
# its & would split the command.
while IFS= read -r seg; do
	check_segment "$seg"
done < <(printf '%s\n' "$CMD" | awk '{ gsub(/[0-9]*>&[0-9]/, ""); gsub(/&&|\|\||[;|&]/, "\n"); print }')
exit 0
