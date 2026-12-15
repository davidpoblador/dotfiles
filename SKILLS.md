# Agent skills

Skills are `SKILL.md` bundles following the
[Agent Skills standard](https://agentskills.io/home). The *format* is portable —
Claude Code, Codex, Gemini CLI, opencode and pi all read the same file. The
*distribution* is not: every publisher blesses a different install path, so
there is no single command that covers them all.

This file records what is installed today and the blessed way to install each,
so the set can be rebuilt deliberately rather than accumulated.

## How agents find skills

`~/.agents/skills/<name>` is the shared location. Codex, Gemini CLI, opencode
and pi discover it natively, so a skill placed there needs no per-agent step:

| Agent | Reads |
|---|---|
| Codex | `$HOME/.agents/skills` |
| Gemini CLI | `~/.agents/skills` (alias for `~/.gemini/skills`) |
| opencode | `~/.agents/skills` |
| pi | `~/.agents/skills` |
| Claude Code | `~/.claude/skills` and its plugin cache — never `~/.agents/skills` |

mise fills both directories from `[skills]` in
`base/.config/mise/config.dev.toml` (dev machines only). A skill goes to
`~/.claude/skills` **only if no plugin already provides it**, otherwise Claude
Code loads it twice and burns context in every session. A `dirs` list on an
entry decides which of the two directories it reaches.

### Synced from claude.ai

A session signed in with claude.ai also loads what's turned on for the
account. Its skills land in `~/.claude/skills/synced/`, listed as
`anthropic-skills:<name>` (some are always on, such as `pdf` and `xlsx`), and
its plugins as `<name>@synced`. Neither goes through `enabledPlugins`, and
mise passes neither to the other agents.

- **Skills** ignore plugin toggles; `skillOverrides` in
  `base/.claude/settings.json` turns off the ones that are claude.ai-only or
  clash with our rules, and lists the file-format ones by name only.
  `chrome-browser` and `google-workspace` stay in full.
- **Plugins** don't sync (`syncClaudeAiPlugins: false`), so turning one on for
  claude.ai chat never adds to every terminal session. `enabledPlugins` is the
  only way a plugin reaches Claude Code.
- **Connectors** (Gmail, Drive, Sheets) are separate from both and still sync
  as `claude.ai <Name>` MCP servers; `deniedMcpServers` blocks the unwanted
  ones by name.

Check with `/skills` (section "claude.ai sync") and `claude plugin list`.
Background: digs `claude-ai-plugins`.

## What is installed

Two sources:

- **`[skills]` in `base/.config/mise/config.dev.toml`**, for every skill that
  is only a skill: the ones written here and the ones from plugins that ship
  nothing else (frontend-design, alltuner's vacant, selfmail, reference, fleet,
  brand and oss). Each entry is pinned to the commit it was fetched at;
  `mise upgrade` (run by `bubu` and the maintenance job) moves it on. New
  commits wait out mise's one-day release-age hold like tool releases do;
  `bubu --now` takes them at once.
- **Claude Code plugins in `base/.claude/settings.json`**, where Claude Code
  needs more than the skill: an MCP server (cloudflare), a language server
  (astral), an agent or hooks (impeccable, i-have-adhd). Their skills reach the
  other agents through `[skills]` entries limited to `~/.agents/skills`.

A tool installed with mise's `packslip:` backend can ship its own skill (fnox
does); `mise skills sync` links those too.

`ast-grep`, `feature-dev`, `figma`, `resend`, and the `clangd` and
`typescript` LSP plugins are installed but set to `false` in `enabledPlugins`.
An enabled plugin lists its skills and MCP instructions in every request, and
these are unused in most repos (digs `agent-session-friction`; `/doctor` on
2026-11-18: figma alone was about 1.8k tokens a session for one use ever).
`[skills]` doesn't declare them either, so the other agents don't see them.

Turn one on for one repo only, with `true` in that repo's settings (project
settings beat user settings), then start a new session there. Use the
checked-in `.claude/settings.json` when everyone working in the repo needs it
(a project template can ship it that way to every project made from it),
or the gitignored `.claude/settings.local.json` for this machine only. For
figma:

```json
{ "enabledPlugins": { "figma@claude-plugins-official": true } }
```

Merge that key into the file if it already exists. `/plugin` would turn it on
everywhere instead, by writing this tracked file through its symlink.

### From the official marketplace — Claude Code only

`claude-plugins-official` is Claude Code's built-in marketplace, backed by the
public `anthropics/claude-plugins-official` repo. Install from it only: the
older `claude-code-plugins` marketplace (`anthropics/claude-code`) carries
stale copies of the same plugins, and installing both loads them twice.

Installed: `feature-dev`, `figma`, and the `clangd`, `gopls`,
`rust-analyzer`, `swift` and `typescript` LSP plugins. `frontend-design` is
only a skill, so it comes from `[skills]` (path
`plugins/frontend-design/skills/frontend-design` in that repo).

`commit-commands` is not installed: `/land` covers its commit-push-PR flow and
also merges and returns to main, and its `/clean_gone` deletes branches without
checking them for unpushed commits first.

```
/plugin install feature-dev@claude-plugins-official
/plugin install figma@claude-plugins-official
```

`figma` connects Figma's remote MCP server (`mcp.figma.com`), signed in through
`/plugin`. It works without the desktop app, which the local server
(`127.0.0.1:3845`) needs running; the local one also requires a paid Dev or Full
seat, while the remote one works on the free Starter plan at about 20 calls a
month. Work from links to frames: selecting in the app only reaches the local
server.

Install them at user scope only. A project-scope install is recorded against
that project's path and outlives it when the directory is deleted.

### cloudflare/skills

Four documented methods, none marked preferred. For Claude Code, the plugin,
because it also carries an MCP server:

```
/plugin marketplace add cloudflare/skills
/plugin install cloudflare@cloudflare
```

The other agents get the skills from `[skills.cloudflare]` (`path =
"skills/*"`, linked into `~/.agents/skills` only), which follows the repo's
default branch rather than the plugin's release.

### resend/resend-skills — 5 skills

One documented method, which prompts for which skills to take:

```bash
npx skills add resend/resend-skills
```

Ships an MCP server. Skills: `resend`, `resend-cli`, `react-email`,
`agent-email-inbox`, `email-best-practices`.

### ast-grep/agent-skill — 2 skills

The README explicitly recommends the CLI over its own marketplace:

```bash
npx skills add ast-grep/agent-skill
```

Skills: `ast-grep`, `outline`. Neither covers rewriting code; that is
`ast-grep-rewrite`, written here (below), which is self-contained for the
patterns it needs. The plugin is off (see above): it went unused, and
`ast-grep --help` covers search.

### astral-sh/claude-code-plugins — 3 skills

Claude Code plugin; the other agents get its skills from `[skills.astral]`.

```
/plugin marketplace add astral-sh/claude-code-plugins
/plugin install astral@astral-sh
```

It also declares `ty` as the LSP server for `.py` and `.pyi` files, which gives
Claude Code its Python LSP tool and the type diagnostics after each edit. That,
not the skills, is why it stays enabled.

Skills: `ruff`, `ty`, `uv` — invoked as `/astral:<skill>`. Note their
`SKILL.md` files omit the `name` frontmatter field, so the skills CLI skips
them with a warning.

### pbakaus/impeccable — 1 skill

Blessed path is its own installer, which compiles a build for the detected
harness:

```bash
npx impeccable install     # update with: npx impeccable update
```

`npx skills add pbakaus/impeccable` also works but its docs call that "one
shared build for all harnesses rather than the one compiled for yours". The
Claude marketplace (`/plugin marketplace add pbakaus/impeccable`) is a third
option, and the one used here, because it ships an agent and hooks alongside
the skill. The other agents get the skill from `[skills.impeccable]`.

### alltuner — skills only

All from `[skills]`, linked for every agent:

| Entry | Repo | Skills |
|---|---|---|
| `vacant`, `selfmail` | `alltuner/skills` (public) | `vacant`, `selfmail` |
| `reference` | `alltuner/reference` | `new-project`, `update-project` |
| `fleet` | `alltuner/infrastructure` | `deploy-app` |
| `brand` | `alltuner/meta` | `identity`: a reference project's name, owner, footer, profiles and mark, from `projects.yaml` |
| `oss` | `alltuner/oss` | `oss-docs` |

The last four repos are private, so their entries use `git::ssh://` sources and
fetch with the SSH access bootstrap already needs. Each repo also publishes the
same skills as a Claude Code plugin for people who don't use this setup; as
skills here they lose the plugin prefix (`new-project`, not
`reference:new-project`). If one of those plugins grows hooks or an MCP
server, it moves back to `enabledPlugins` like cloudflare.

### ayghri/i-have-adhd — 1 skill

```
/plugin marketplace add ayghri/i-have-adhd
/plugin install i-have-adhd@i-have-adhd
```

`i-have-adhd` shapes responses for an ADHD reader: answer or command first,
numbered steps, one concrete next action, no preamble or closers. It sets
`disable-model-invocation: true`, so it only runs when invoked as
`/i-have-adhd`, and stays on for the session until "stop adhd mode".

The plugin registers a `SessionStart` hook that injects the ruleset into every
session, but only when the opt-in flag `~/.claude/.i-have-adhd-always` exists.
The flag is not created here; without it the hook exits immediately.

The upstream also publishes Codex, Gemini, opencode and Cursor builds, but
`[skills.i-have-adhd]` already links its `SKILL.md` into `~/.agents/skills`,
so installing one of those on top would load the skill twice.

### openai/codex-plugin-cc — Codex from Claude Code

```
/plugin marketplace add openai/codex-plugin-cc
/plugin install codex@openai-codex
```

Runs work on the Codex plan, only when David asks: `/codex:review` and
`/codex:adversarial-review` (read-only), `/codex:rescue` (hand a task to Codex),
`/codex:transfer` (continue the session in Codex), plus `status`, `result` and
`cancel` for background jobs. It needs `codex login` on each machine.

Its `codex-rescue` agent says to use it proactively, so `permissions.ask` holds
`Agent(subagent_type:codex:codex-rescue)`: every hand-off asks first. The plugin
also registers `SessionStart`, `SessionEnd` and `Stop` hooks (a `node` run each).
The `Stop` review gate stays off unless `/codex:setup --enable-review-gate` turns
it on; leave it off.

## Written here, deployed by this repo

Personal workflow skills, kept in `skills/<name>/SKILL.md` at the repo root
and declared as `path:` entries in `[skills]`, one per skill (a `path:` source
takes no `*`). The links point at the checkout, so an edit is live at once.
`dispatch`, `dig` and `dig-context` drive `claude --bg`, so their entries set
`dirs = [".claude/skills"]`; the others reach every agent.

| Skill | Does |
|---|---|
| `land` | Commit, push, open a PR, squash-merge it and return to an updated main checkout: what "ship it" means. Claude Code offers it as `/land`; Codex and pi read it as a skill |
| `dispatch` | Hands a piece of work to a detached background session homed in a chosen directory, so it runs outside the calling session's context |
| `dig` | Starts an investigation in the research workbench at `~/repos/digs` as a background session. Declines to fire when the session is already inside that repo, where the repo's own instructions take over |
| `dig-context` | The same, for a question that only makes sense given the conversation it came out of: writes that history to a `context.md` the session reads, copies into the dig and cites |
| `browser-automation` | How to use Browse, the chrome-devtools CLI and Safari on the agent browser. The global CLAUDE.md keeps only the hard rules and points here, so the how-to loads only in sessions that touch a browser |
| `ast-grep-rewrite` | Teaches structural rewrites with the ast-grep CLI (`run --rewrite -U`, YAML `fix:` and `transform`), checked with the formatter and type checker. Complements the upstream `ast-grep` skill, which covers search only |

`dispatch`, `dig` and `dig-context` write the prompt to a file and launch it with `claude-bg-dispatch`; the
mechanics, and the traps that wrapper exists for, are in TOOLS.md under
*Background Claude sessions*. None of them restates the conventions of the repo
it dispatches into: a dispatched session reads those on arrival, and keeping one
copy of them is the whole point.

The split between `dig` and `dig-context` is **what the dispatched session could
find out by itself**. Repos, logs and changelogs are recoverable, and it reads
them faster than a caller can fetch them. A conversation is not: once the
session that held it ends, what was tried and ruled out is gone. So the default
is to dispatch immediately and let it read, and the exception is to spend real
time writing down only what would otherwise be lost.

terminal-browser links its own agent skill, outside this repo. `mise bootstrap`
records `yes` in `~/.local/state/terminal-browser/skills-choice` and runs
`terminal-browser setup`, which symlinks the skill into `~/.claude/skills`,
`~/.agents/skills` and the other agents' skill dirs. mise's prune removes only
links it made, so it leaves those alone. Browse on Helium stays the agents' browser for driving pages.

## Documented, not installed by default

Useful, deliberately not enabled. Install when a project needs them, then
remove again.

| Skill set | Install |
|---|---|
| **expo** — 21 skills (`eas-*`, `expo-*`), agents, MCP server | `/plugin install expo@claude-plugins-official` |
| **stripe** — 7 skills, commands, agents, MCP server | `/plugin install stripe@claude-plugins-official` |
| **fastapi** | `npx skills add fastapi/fastapi --skill fastapi` |
| **shadcn** | `npx skills add shadcn/ui --skill shadcn` |
| **remotion-best-practices** | `npx skills add remotion-dev/skills` |
| **find-skills** | `npx skills add vercel-labs/skills --skill find-skills` |

expo and stripe come from the official marketplace above; don't add a second
copy from a publisher's own marketplace (`stripe/ai`). The other four are installed straight from their upstreams rather than through a
re-host.

## Adding a skill

Add an entry to `[skills]` in `base/.config/mise/config.dev.toml` (`source`,
`path`, and `dirs` when only some agents should get it), then:

```bash
mise install
mise skills sync --global
```

A plugin that is only skills goes there too, not in `enabledPlugins`. One that
also ships an MCP server, a language server, an agent or hooks stays a plugin,
with a `[skills]` entry limited to `dirs = [".agents/skills"]` for the other
agents. A skill wanted in one project only goes in that project's `mise.toml`.

## Removing a skill

- Plugin-provided: set it to `false` in `enabledPlugins` and restart Claude
  Code. Deleting the line doesn't disable it: a plugin with no entry falls back
  to its own `defaultEnabled`. A plugin is all-or-nothing; its MCP server,
  commands and agents go with it.
- Declared in `[skills]`: delete the entry; the next sync removes the link
  (`prune = true`).

## Checking what an agent sees

```bash
mise skills ls
ls ~/.agents/skills ~/.claude/skills
codex exec "list the skills you can see"
```
