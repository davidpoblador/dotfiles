#!/usr/bin/env bash
# ABOUTME: Stop / UserPromptSubmit hook: tells Rex how many board questions (🙋 lines) the last
# ABOUTME: reply left for David, as a program-status record, and clears it when he replies.
#
# Rex's program-status protocol (OSC 7501) turns a "blocked" record into a tab mark, an
# Activity entry and a sound. The record uses its own id ("questions"), so it sits beside
# the status Claude Code reports itself instead of replacing it. Hooks have no controlling
# terminal, so the sequence goes to the terminal device of the claude process that ran the
# hook. Outside Rex, or in a session without a terminal, it does nothing.
set -uo pipefail

[ -n "${REX_BLOCK:-}" ] || exit 0
dev=$(ps -o tty= -p "$PPID" 2>/dev/null | tr -d ' ')
case "$dev" in ""|"??") exit 0 ;; esac
tty="/dev/$dev"
[ -w "$tty" ] || exit 0

input=$(cat)
event=$(printf '%s' "$input" | jq -r '.hook_event_name // empty')

report() {
  printf '\033]7501;id=questions:%s\033\\' "$1" > "$tty" 2>/dev/null || true
}

case "$event" in
  UserPromptSubmit)
    report "state=clear"
    ;;
  Stop)
    transcript=$(printf '%s' "$input" | jq -r '.transcript_path // empty')
    [ -f "$transcript" ] || exit 0
    # The last assistant entry that has text is the reply David sees.
    reply=$(tail -n 400 "$transcript" |
      jq -rs '[.[] | select(.type == "assistant")
                   | [.message.content[]? | select(.type == "text") | .text] | join("\n")
                   | select(. != "")] | last // ""' 2>/dev/null)
    count=$(printf '%s\n' "$reply" | grep '^🙋' | grep -vc 'nothing for you')
    if [ "${count:-0}" -gt 0 ]; then
      if [ "$count" -eq 1 ]; then text="1 question waiting"; else text="$count questions waiting"; fi
      report "state=blocked:kind=question:app=claude-board:msg=$(printf '%s' "$text" | base64)"
    else
      report "state=clear"
    fi
    ;;
esac
exit 0
