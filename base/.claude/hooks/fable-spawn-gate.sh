#!/usr/bin/env bash
# ABOUTME: PreToolUse(Agent) hook: asks David before any subagent spawn on fable
# ABOUTME: (a model: fable override, or the architect agent, which runs on fable).
#
# A fork runs on the session's own model and its tool input names none, so a
# fork is caught only when it carries an explicit fable override.
set -uo pipefail

INPUT=$(cat)
MODEL=$(printf '%s' "$INPUT" | jq -r '.tool_input.model // empty | ascii_downcase')
TYPE=$(printf '%s' "$INPUT" | jq -r '.tool_input.subagent_type // empty')

case "$MODEL" in *fable*) ;; *) [ "$TYPE" = architect ] || exit 0 ;; esac

jq -nc --arg r "Fable spawn (model: ${MODEL:-from agent}, agent: ${TYPE:-default}). Fable runs need David's yes for this task; approve here only if he gave it." \
	'{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'
