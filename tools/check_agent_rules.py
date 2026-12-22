#!/usr/bin/env python3
# ABOUTME: Fails when Claude Code's Bash allow rules and the shared Codex rules drift
# ABOUTME: apart, apart from the commands listed below as Claude-only on purpose.
import json
import re
import sys
from pathlib import Path

CLAUDE_SETTINGS = Path("base/.claude/settings.json")
CODEX_RULES = Path("dev/.codex/rules/shared.rules")

# Claude auto mode drops these broad rules and reviews the commands instead;
# in Codex they would run interpreters or arbitrary recipes outside the sandbox.
REVIEWED_BY_BOTH = {"bun", "just", "python", "time", "uv"}
# These already run inside Codex's sandbox: an allow rule would only take them
# out of it. Docker stays out because it can write anywhere on the host.
SANDBOXED_IN_CODEX = {
    "djlint", "docker build", "mkdir", "msgattrib", "msgfmt",
    "ruff", "rumdl", "sed", "ty", "unzip",
}
CLAUDE_ONLY = REVIEWED_BY_BOTH | SANDBOXED_IN_CODEX


def claude_prefixes() -> set[str]:
    allow: list[str] = json.loads(CLAUDE_SETTINGS.read_text())["permissions"]["allow"]
    found: set[str] = set()
    for rule in allow:
        match = re.fullmatch(r"Bash\((.+):\*\)", rule)
        if rule.startswith("Bash(") and not match:
            sys.exit(f"{CLAUDE_SETTINGS}: not a prefix rule, can't mirror: {rule}")
        if match:
            found.add(match.group(1))
    return found


def codex_prefixes() -> set[str]:
    found: set[str] = set()
    for pattern, decision in re.findall(
        r'prefix_rule\(pattern=\[([^]]*)\], decision="(\w+)"\)', CODEX_RULES.read_text()
    ):
        if decision != "allow":
            sys.exit(f"{CODEX_RULES}: only allow rules are mirrored: {pattern}")
        found.add(" ".join(re.findall(r'"([^"]*)"', pattern)))
    return found


def main() -> None:
    claude = claude_prefixes()
    codex = codex_prefixes()
    problems = [f"allowed in Claude, missing from Codex: {p}" for p in sorted(claude - CLAUDE_ONLY - codex)]
    problems += [f"allowed in Codex, missing from Claude: {p}" for p in sorted(codex - claude)]
    problems += [f"Claude-only but allowed in Codex: {p}" for p in sorted(codex & CLAUDE_ONLY)]
    problems += [f"Claude-only entry no longer in Claude's list: {p}" for p in sorted(CLAUDE_ONLY - claude)]
    if problems:
        sys.exit("\n".join(problems))


if __name__ == "__main__":
    main()
