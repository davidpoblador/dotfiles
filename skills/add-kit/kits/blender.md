# Blender

Checked 2026-12-22 with Blender 5.3.1 on macOS.

**For:** 3D product renders, animations, diagrams in 3D, game assets, anything
built from code and rendered again later.
**Not for:** 2D charts, or a one-off image an image model can make.

## Required

Blender itself is declared in `mise.dev.toml` (`brew-cask:blender`), so every dev
Mac has it. If `/Applications/Blender.app` is missing, run
`mise -C ~/repos/dotfiles -E dev bootstrap packages apply brew-cask:blender`. It
is a large install, so ask first.

Skills, in the project's `mise.toml`:

```toml
[skills.blender]
source = "github:EL4CTEO/blender-skills"
ref = "164b01d081a3a45920402b527c0dddb4b02a3b14"
path = "skills/*"
```

That is release 2.1.1: 28 skills (modelling, materials, rigging, animation,
rendering, export checks), about 1,600 tokens a session. The first
`mise install` takes two to three minutes.

Rules for the project's `AGENTS.md`:

- Scripts are the source of truth: `scripts/` builds each scene, headless.
- Preview small, look at the image, then render at full quality. A script that
  ran without errors is not a finished scene.
- Never overwrite a `.blend` file someone edited by hand: save a new version.
- Renders, caches and large assets stay out of git. Say where they live.
- One agent per `.blend` file or open Blender at a time.

## Check

```bash
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 1 --python scripts/build.py
```

`--python-exit-code 1` matters: without it a failing script still exits 0.

## Optional: live editing through MCP

Only for working on a scene open in Blender, together with the user. The server
is [Blender Lab's own](https://projects.blender.org/lab/blender_mcp), v1.0.3:
a Blender add-on that listens on `localhost:9876`, and a stdio server that
works with Claude Code and Codex. It has no telemetry, updater or asset
downloads. It runs any Python the agent sends, with your user's access to files
and network. The socket has no password, so any local process can use it, and
its built-in sandbox only discourages a few mistakes. Its bundled API reference
and manual are for Blender 5.1: confirm details in the running Blender.

### Once per machine

No Blender window is needed. Quit Blender first: an open one can overwrite the
change when it quits. If Blender 5.3 has never saved preferences and an older
version's settings exist, first open 5.3 once and choose whether to import
them.

The first command installs and enables the add-on. The second downloads and
builds the server ahead of time, because a first start can take longer than an
agent waits.

```bash
f="$(mktemp -d)/mcp-1.0.3.zip" && curl -fsSLo "$f" https://projects.blender.org/lab/blender_mcp/releases/download/v1.0.3/mcp-1.0.3.zip && echo "a7a9da816192502e5a0a202a396444e266b47d8fc4f74ad4698048bd43040707  $f" | shasum -a 256 -c - && /Applications/Blender.app/Contents/MacOS/Blender --command extension install-file -r user_default -e "$f"
uvx --from "git+https://projects.blender.org/lab/blender_mcp@2cea8d566dde07fbac28a61d698909d69724e853#subdirectory=mcp" blender-mcp --help
```

To remove the add-on:

```bash
/Applications/Blender.app/Contents/MacOS/Blender --command extension remove mcp
```

### In the project

Claude Code, `.mcp.json` (it asks to approve the server on first use):

```json
{
  "mcpServers": {
    "blender": {
      "command": "uvx",
      "args": ["--from", "git+https://projects.blender.org/lab/blender_mcp@2cea8d566dde07fbac28a61d698909d69724e853#subdirectory=mcp", "blender-mcp"],
      "env": { "BLENDER_PATH": "/Applications/Blender.app/Contents/MacOS/Blender" }
    }
  }
}
```

Codex, `.codex/config.toml` (read only in a trusted project, and
`codex mcp add` writes to the user config instead):

```toml
[mcp_servers.blender]
command = "uvx"
args = ["--from", "git+https://projects.blender.org/lab/blender_mcp@2cea8d566dde07fbac28a61d698909d69724e853#subdirectory=mcp", "blender-mcp"]
env = { BLENDER_PATH = "/Applications/Blender.app/Contents/MacOS/Blender" }
startup_timeout_sec = 120
```

`BLENDER_PATH` is for the tools ending in `_for_cli`, which read a `.blend`
file without an open Blender.

### Each session

Start Blender with online access, which the add-on requires even for
`localhost`. Without it the add-on stays off, unless "Allow Online Access" is
on in Preferences. With it, Blender may also fetch its own online content.

```bash
/Applications/Blender.app/Contents/MacOS/Blender --online-mode
```

Save the scene before the agent touches it, then ask it to list the objects to
prove the connection.

### Tested

With a throwaway Blender profile: the add-on install, Claude Code and Codex
connecting (26 tools), and a test client running code and a screenshot in an
open Blender. Not tested: an agent's model calling the tools in a real session,
and a second machine.

## Ruled out for now

- [MCP for Blender](https://github.com/ahujasid/mcp-for-blender) 2.7.0: more
  features (asset libraries, 3D generation), but it sends usage data by
  default, puts paid-plan messages in tool replies, and its add-on can be
  updated past the version you pinned. Reconsider only if a project needs those
  services. Judged from its source, not run.
- `arjun988/blender-skills`: 95 skills built around MCP, more than this needs.
- `bpy-dev/blender-mcp`, `dcc-mcp/dcc-mcp-blender` and
  `thanhdongnguyen/Blender-Skill`: small projects, no need shown.
- A Blender skill from Anthropic or OpenAI: their skill repos have none. The
  Blender connector in Claude Desktop is the Lab server above.
