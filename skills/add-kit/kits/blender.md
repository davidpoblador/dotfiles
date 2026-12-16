# Blender

Checked 2026-12-16 with Blender 5.3.1 on macOS.

**For:** 3D product renders, animations, diagrams in 3D, game assets, anything
built from code and rendered again later.
**Not for:** 2D charts, or a one-off image an image model can make.

## Required

Blender itself: `brew install --cask blender` if `/Applications/Blender.app` is
missing. It is a large install, so ask first.

Skills, in the project's `mise.toml`:

```toml
[skills.blender]
source = "github:EL4CTEO/blender-skills"
ref = "1c54784c5d8fa96e542fa0d570c0db1124cf7073"
path = "skills/*"
```

28 skills (modelling, materials, rigging, animation, rendering, export checks),
about 2,200 tokens a session. The first `mise install` takes two to three minutes.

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

Only for working on a scene open in Blender, together with the user.
[MCP for Blender](https://github.com/ahujasid/mcp-for-blender) runs any Python
the agent sends, with Blender's access to files and network. Not tested here:
install its add-on with `uvx mcp-for-blender@2.6.7 install-addon`, then in
`.mcp.json`:

```json
{
  "mcpServers": {
    "blender": {
      "command": "uvx",
      "args": ["mcp-for-blender@2.6.7"],
      "env": { "DISABLE_TELEMETRY": "true" }
    }
  }
}
```

It sends anonymous usage data unless `DISABLE_TELEMETRY` is set. Save the scene
before the agent touches it, and don't download assets with unclear licenses.

## Ruled out for now

- Blender Lab's own MCP server: still experimental.
- `bpy-dev/blender-mcp`, `dcc-mcp/dcc-mcp-blender` and
  `thanhdongnguyen/Blender-Skill`: small projects, no need shown yet.
