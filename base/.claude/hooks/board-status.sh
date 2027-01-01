#!/usr/bin/env bash
# ABOUTME: Stop / UserPromptSubmit hook: tells Rex how many board questions (🙋 lines) the last
# ABOUTME: reply left for David, and saves the board lines for the Rex board pane.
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

# The board pane (~/.config/rex/board.lua) reads one file per session: the board lines of its
# last reply, with the indented lines under each one, and the text above them as context. A
# background session has no pane: its REX_BLOCK is the pane it was started from, so the file
# names its job as well.
boards="$HOME/.cache/claude-board"
write_board() {
  local id file job=
  id=$(printf '%s' "$input" | jq -r '.session_id // empty' | tr -cd 'A-Za-z0-9-')
  [ -n "$id" ] || return 0
  file="$boards/$id.json"
  [ -d "$HOME/.claude/jobs/${id:0:8}" ] && job=${id:0:8}
  (umask 077; mkdir -p "$boards")
  find "$boards" -name '*.json' -mtime +7 -delete 2>/dev/null
  (umask 077; printf '%s' "$input" | jq --arg block "$REX_BLOCK" --arg job "$job" '
    {id: .session_id, block: $block, name: ((.cwd // "?") | sub("/\\.(claude/)?worktrees/.*"; "") | split("/") | last), updated: (now | todate),
     context: ((.last_assistant_message // "") | split("\n") | .[:(map(test("^(🙋|🤖|⏳|⛔|✅)")) | index(true)) // length] | join("\n") | sub("\\s+$"; "")),
     items: (reduce ((.last_assistant_message // "") | split("\n")[]) as $l ({items: [], open: false};
       if ($l | test("^(🙋|🤖|⏳|⛔)")) and ($l | test("nothing for you") | not)
       then .items += [{line: $l, detail: []}] | .open = true
       elif .open and ($l | test("^(&nbsp;|\\s)+\\S")) then .items[-1].detail += [$l]
       else .open = false end) | .items)}
    + if $job == "" then {} else {job: $job} end' > "$file.tmp" 2>/dev/null) || { rm -f "$file.tmp"; return 0; }
  if [ "$(jq '.items | length' "$file.tmp")" -gt 0 ]; then mv "$file.tmp" "$file"; else rm -f "$file.tmp" "$file"; fi
}

report() {
  printf '\033]7501;id=questions:%s\033\\' "$1" > "$tty" 2>/dev/null || true
}

case "$event" in
  UserPromptSubmit)
    report "state=clear"
    ;;
  Stop)
    write_board
    # The reply David sees comes in the hook input. The transcript file is written
    # asynchronously and can still end with the previous reply when Stop fires.
    reply=$(printf '%s' "$input" | jq -r '.last_assistant_message // ""')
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
