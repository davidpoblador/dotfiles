#!/usr/bin/env -S uv run --quiet --script
# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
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
REVIEWED_BY_BOTH = {"bun", "just", "time", "uv"}
# These already run inside Codex's sandbox: an allow rule would only take them
# out of it.
SANDBOXED_IN_CODEX = {
    "djlint", "mkdir", "msgattrib", "msgfmt", "ruff", "rumdl", "sed", "ty", "unzip",
}
# Left out of Codex on purpose: a docker build runs with the host's access.
CLAUDE_ONLY = REVIEWED_BY_BOTH | SANDBOXED_IN_CODEX | {"docker build"}

# The only line forms the rules file may hold, so nothing the check can't read
# (a default decision, alternatives, a multi-line rule) slips past it.
RULE = re.compile(r'prefix_rule\(pattern=\[("[\w.-]+"(?:, "[\w.-]+")*)\], decision="allow"\)')
HOST = re.compile(r'host_executable\(name="([\w.-]+)", paths=\[\]\)')


def claude_prefixes() -> set[str]:
    allow: list[str] = json.loads(CLAUDE_SETTINGS.read_text())["permissions"]["allow"]
    found: set[str] = set()
    for rule in allow:
        match = re.fullmatch(r"Bash\((.+):\*\)", rule)
        if (rule == "Bash" or rule.startswith("Bash(")) and not match:
            sys.exit(f"{CLAUDE_SETTINGS}: not a prefix rule, can't mirror: {rule}")
        if match:
            found.add(match.group(1))
    return found


def codex_prefixes() -> set[str]:
    found: set[str] = set()
    pinned: set[str] = set()
    for number, line in enumerate(CODEX_RULES.read_text().splitlines(), 1):
        line = line.rstrip()
        if not line or line.startswith("#"):
            continue
        if rule := RULE.fullmatch(line):
            found.add(" ".join(re.findall(r'"([^"]*)"', rule.group(1))))
        elif host := HOST.fullmatch(line):
            pinned.add(host.group(1))
        else:
            sys.exit(f"{CODEX_RULES}:{number}: not a one-line allow rule or host_executable pin: {line}")
    programs = {prefix.split()[0] for prefix in found}
    if programs != pinned:
        sys.exit(f"{CODEX_RULES}: host_executable pins {sorted(pinned)} must match the rules' programs {sorted(programs)}")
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
