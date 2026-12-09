#!/usr/bin/env bash
# ABOUTME: PreToolUse(Agent) hook: asks David before any subagent spawn on fable:
# ABOUTME: a model override naming fable, or an `architect` agent (fable in apps).
#
# Apps not yet updated to the reference's single `worker` still ship a
# repo-local `architect` agent on fable. A spawn with no model runs on the
# session's own model, and its tool input names none, so the hook can only see
# an explicit fable override.
set -uo pipefail

INPUT=$(cat)
MODEL=$(printf '%s' "$INPUT" | jq -r '.tool_input.model // empty | ascii_downcase')
TYPE=$(printf '%s' "$INPUT" | jq -r '.tool_input.subagent_type // empty')

case "$MODEL" in *fable*) ;; *) [ "$TYPE" = architect ] || exit 0 ;; esac

jq -nc --arg r "Fable spawn (model: ${MODEL:-from agent}, agent: ${TYPE:-default}). Fable runs need David's yes for this task; approve here only if he gave it." \
	'{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'
