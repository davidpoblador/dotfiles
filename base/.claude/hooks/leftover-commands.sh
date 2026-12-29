#!/usr/bin/env bash
# ABOUTME: SubagentStop hook: when a subagent stops while a background command it started still
# ABOUTME: runs, sends it back once with the commands named, so nothing stuck is left behind.
#
# background_tasks covers the whole session, so the subagent's own transcript tells which tasks
# are its own: Claude Code prints a task's id there when it starts one or moves a slow command
# to the background. A subagent that waits for a long run ends its turn again and is let through.
set -uo pipefail

input=$(cat)
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active')" = true ] && exit 0
transcript=$(printf '%s' "$input" | jq -r '.agent_transcript_path // empty')
[ -f "$transcript" ] || exit 0

leftovers=$(
	printf '%s' "$input" |
		jq -r '.background_tasks[]? | select(.type == "shell" or .type == "monitor")
			| [.id, (.command // .description // "" | gsub("\\s+"; " ") | .[:200])] | join(" ")' |
		while read -r id command; do
			grep -qE "(ID: |task )$id([^A-Za-z0-9]|$)" "$transcript" && printf -- '- %s: %s\n' "$id" "$command"
		done
)
[ -n "$leftovers" ] || exit 0

jq -nc --arg reason "Background commands you started are still running:
$leftovers
Stop each one you no longer need with TaskStop, and leave any you did not start. A command that should take seconds and still runs is stuck: a loop on pgrep matches its own command line, and a bare cat waits for input. If your work waits for one of these to finish, end your turn again: its completion notice wakes you." \
	'{decision: "block", reason: $reason}'
