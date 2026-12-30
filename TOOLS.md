# Tools

### Homebrew packages

Declared in `mise.dev.toml` (`[bootstrap.packages]`), installed by
`mise bootstrap` on macs. Add one with `mise bootstrap packages use
brew:<name>` (or `brew-cask:`) after checking the name on formulae.brew.sh; remove with
`packages prune` after deleting the entry.

Macs have no `brew` command: mise installs formulae and casks itself. On a mac
that had Homebrew installed, `/opt/homebrew/bin/brew` is deleted so nothing runs
it by accident (`git -C /opt/homebrew checkout bin/brew` restores it). Never
run Homebrew's uninstaller: it deletes the prefix that mise installs into.

#### Shell and terminal

| Package | Description |
|---|---|
| mas | Mac App Store CLI |
| tmux | Terminal multiplexer |
| zsh-completions | Additional zsh completions |
| zsh-syntax-highlighting | Syntax highlighting for zsh |

#### Everyday CLI utilities

| Package | Description |
|---|---|
| chafa | Render images as ANSI art |
| curl | HTTP client |
| d2 | Declarative diagramming language |
| duckdb | In-process SQL analytics engine |
| ffmpeg | Audio/video processing |
| fileicon | Set custom file and folder icons |
| fx | Terminal JSON viewer |
| imagemagick | Image manipulation |
| jless | Read-only JSON viewer with vim keybindings |
| jnv | Interactive jq |
| jq | JSON processor |
| knock | Port-knock client |
| litecli | SQLite CLI with autocomplete |
| mole | Deep clean and optimize macOS |
| mosh | Latency-tolerant SSH replacement |
| potrace | Trace bitmaps into vector graphics |
| poppler | PDF toolkit: pdftotext, pdfimages, pdftoppm |
| pv | Pipe progress meter |
| qrencode | QR code generator |
| rsync | File sync |
| sc-im | Terminal spreadsheet editor |
| shfmt | Shell script formatter |
| silicon | Code screenshot generator |
| telnet | Telnet client |
| tokei | Code stats by language |
| tree | Directory listing |
| typst | Markup-based typesetting system |
| watchexec | Run commands on file changes |
| watchman | File-watching service (RN / Xcode tooling) |
| wget | HTTP client |
| yq | YAML/XML/TOML processor |
| yt-dlp | Video downloader |
| zbar | Barcode and QR reader |

#### Modern Unix replacements

| Package | Replaces | Description |
|---|---|---|
| broot | tree/find | Interactive directory navigator |
| cheat | man (examples) | Community-driven cheatsheets |
| curlie | curl | curl with httpie-style output |
| duff | diff (files) | Duplicate file finder |
| gping | ping | Ping with graph |
| httpie | curl | HTTP client with intuitive syntax |
| procs | ps | Process viewer |
| the_silver_searcher | grep | Fast code search (ag) |
| tlrc | man/tldr | Simplified man pages |

#### Build toolchain

| Package | Description |
|---|---|
| cmake | Build system generator |
| coreutils | GNU core utilities |
| create-dmg | macOS DMG builder (release scripts) |
| node | JavaScript runtime for tooling that needs system node |
| protobuf | Protocol Buffers compiler |
| sentencepiece | Text tokenizer |

#### Apple platform development

| Package | Description |
|---|---|
| cocoapods | Dependency manager for Cocoa projects |
| xcodegen | Generate Xcode projects from a spec |

#### Git

| Package | Description |
|---|---|
| git | Version control (newer than macOS ships) |
| git-absorb | Auto-fixup staged changes into prior commits |
| tig | Git text-mode interface |

#### AI tooling

| Package | Description |
|---|---|
| macwhisper | Local Whisper transcription (cask) |

#### Apps (casks)

| Package | Description |
|---|---|
| bitwarden | Password manager |
| blender | 3D modelling, rendering and animation, for projects with the blender kit |
| docker-desktop | Docker Desktop (ships the docker CLI and shell completions) |
| gitkraken-cli | GitKraken terminal UI |
| ngrok | Tunnel local ports to public URLs |
| obsidian | Markdown-based knowledge base |
| raycast | Launcher / Spotlight replacement |
| responsively | Multi-viewport browser for responsive dev |
| terminal-browser | Chromium in a terminal pane over kitty graphics (works in Rex). `mise bootstrap` links its agent skill (and repoints the links after a cask upgrade) |
| vlc | Media player |


#### Fonts

| Package |
|---|
| font-jetbrains-mono-nerd-font |

#### Mac App Store

| App | Description |
|---|---|
| DaisyDisk | Disk space analyzer |
| Obsidian Web Clipper | Safari extension to clip web pages into Obsidian |
| Keynote | Presentations |
| Numbers | Spreadsheets |
| Pages | Documents |
| Slack | Team communication |
| Xcode | Apple development tools |

#### Third-party tap formulae

Declare one with its full name, `"brew:owner/tap/formula"`; mise reads the
tap's API metadata, or builds from its Ruby definition when there is none.
Nothing is currently installed that way.

Prefer mise's `github` backend when the upstream publishes GitHub release
binaries, which is what the tap's formula usually downloads anyway: it then
works on Linux too and needs no build. `resend` and `vacant` are installed
that way; see the mise tool list.

Do not reach for `ubi:`. mise removed it in 2026.11.15, and a config that names it fails to install.
Porting an entry across the two means translating the options, not just the
prefix: `github:` has no `tag_regex`, and passing one is silently ignored
rather than rejected. To pick out one package's tags in a monorepo, use
`version_prefix` — `vacant` needs `version_prefix=vacant-v` so that `latest`
skips the `vacant-js-*` and `vacant-py-*` tags, which publish no binaries.

`mise bootstrap packages prune` judges against the *current* formula metadata,
so it also surfaces dependencies that a locally installed formula still links
but its formula no longer declares. `packages upgrade` leaves these alone,
because the version is unchanged and only the dependency graph moved.

When prune lists a library you didn't install directly, check what still needs
it before doing anything. Each installed formula records its runtime
dependencies in its install receipt:

```bash
rg -l '"full_name": ?"<formula>"' /opt/homebrew/Cellar/*/*/INSTALL_RECEIPT.json
```

If something does, that parent is a stale build: keep the library until the
parent's next upgrade rebuilds it against the current dependencies, after which
the library really is an orphan and comes off cleanly. `the_silver_searcher` had been built against
`pcre` while the formula had moved to `pcre2`, and `cairo` against
`python-setuptools` which it no longer needs.

Read `--dry-run` first regardless: an installed formula that no config
declares also shows up here, and the answer then is to declare it or let it go.

### Installed outside Homebrew and mise

Most of these have their own installer wired into the bootstrap task or
`.zshrc`; Rex is a plain manual download.

| Tool | Install method | Description |
|---|---|---|
| mise | curl (`mise.jdx.dev`) | Dev tool version manager |
| antidote | mise bootstrap (git repo) | Zsh plugin manager |
| alltuner | uv tool via bootstrap task | Internal CLI from `alltuner/infrastructure` |
| Rex | Manual download (Superlogical) | Terminal multiplexer and the terminal itself (see below) |

### Mise-managed dev tools

Installed on all profiles:

| Tool | Description |
|---|---|
| ast-grep | Structural code search and rewrite |
| atuin | Shell history search (SQLite-backed) |
| bat | cat replacement with syntax highlighting |
| bottom | top/htop replacement |
| bun | JavaScript runtime and package manager |
| delta | Syntax-highlighting diff pager |
| difftastic | Structural diff tool (`git difftool`) |
| dive | Docker image layer explorer |
| dust | du replacement |
| fd | find replacement |
| frp | Fast reverse proxy |
| fzf | Fuzzy finder |
| gh | GitHub CLI |
| git-lfs | Large file storage |
| glow | Markdown renderer |
| go | Go programming language |
| hugo | Static site generator |
| just | Command runner (like make) |
| lazydocker | Docker TUI |
| lazygit | Git TUI |
| lsd | ls replacement with icons |
| restic | Backup tool |
| ripgrep | grep replacement |
| shellcheck | Shell script linter |
| starship | Cross-shell prompt |
| codex | OpenAI Codex CLI |
| uv | Python package manager |
| zoxide | cd replacement (z) |

Dev profile only:

| Tool | Description |
|---|---|
| arbitre | GitHub Actions linter and local runner (maintained actionlint fork) |
| awscli | AWS CLI |
| cf | Cloudflare CLI |
| age | File encryption (fnox identity format) |
| claude | Claude Code CLI |
| copilot-cli | GitHub Copilot CLI |
| fnox | Secrets manager |
| gcloud | Google Cloud SDK |
| gemini-cli | Google Gemini CLI (declared `npm:@google/gemini-cli`; the bare registry alias fails to build node-pty) |
| git-sprout | Makes `git worktree add` clone files on APFS instead of copying them. A `git` link in `~/.local/share/git-sprout/shim`, first on `PATH`, sends every tool's `worktree add` to it and runs the real git for the rest. `SPROUT_DISABLE=1` turns it off; to remove it, delete that link and the tool entry |
| gopls | Go language server |
| mongosh | MongoDB shell |
| opencode | Open-source terminal coding agent |
| prek | Git hook manager (pre-commit alternative) |
| resend-cli | Resend email CLI |
| ruff | Python linter and formatter |
| rust | Rust programming language |
| rust-analyzer | Rust language server |
| sentry-cli | Sentry release and sourcemap CLI |
| stripe | Stripe CLI |
| ty | Python type checker |
| vacant | Domain availability checker via authoritative DNS |
| vhs | Scripted terminal session recorder |
| zig | Zig programming language |

Mise also auto-installs dependencies on `cd`: runs `uv sync` when `uv.lock` exists without `.venv`, and `bun install` when `bun.lock` exists without `node_modules`.

#### Adding a new mise tool

```bash
mise registry <tool>    # see which backends are available
mise use -g <tool>      # install + add to global config
# then: move the pin from ~/.config/mise/config.toml into the repo copy
# (it is a symlink into the repo, so mise use -g already edited it in place)
```

Prefer backends in this order: **core** (built-in) > **aqua** / **github** (single binary download) > **asdf** (legacy plugin). Core/aqua/github install cleanly. `asdf:` plugins refresh their git repo on every `mise install`/`upgrade`, adding one line of noise per apply — fine for a tool you need, annoying for orphans.

If `mise registry` only lists an `asdf:` backend, you can still use it — or pin another backend explicitly in `config.toml` (e.g. `"aqua:owner/repo" = "latest"`).

Cleaning up an orphan/legacy plugin:

```bash
mise uninstall <tool>           # remove the installed binary
mise plugins uninstall <tool>   # remove the plugin's git repo
mise cache clear <tool>         # flush version cache
```

### Zsh plugins

| Plugin | Description |
|---|---|
| romkatv/zsh-defer | Deferred loading for faster shell startup |
| Aloxaf/fzf-tab | Fuzzy completion using fzf in tab |
| zsh-users/zsh-autosuggestions | Fish-like autosuggestions from history |
| zsh-users/zsh-syntax-highlighting | Fish-like syntax highlighting |

All plugins except zsh-defer are lazy-loaded with `kind:defer`.

### Shell aliases

#### Git

| Alias | Command |
|---|---|
| `ga` | `git add` |
| `gc` | `git commit -m` |
| `gps` | `git push` |
| `gpl` | `git pull` |
| `gs` | `git status` |
| `gco` | `git checkout` |
| `gb` | `git branch` |

#### GitHub

| Alias | Command |
|---|---|
| `ghw` | `gh repo view --web` |
| `ghp` | `gh pr list --web` |
| `ghpr` | `gh pr view --web` |

#### Navigation

| Alias | Command |
|---|---|
| `..` | `cd ..` |
| `...` | `cd ../..` |

#### Python / uv

| Alias | Command |
|---|---|
| `uvpi` | `uv pip install` |
| `uvpc` | `uv pip compile` |
| `uvlu` | `uv lock --upgrade` |
| `toad` | `uvx --from batrachian-toad toad` |

#### Modal

| Alias | Command |
|---|---|
| `mr` | `modal run` |
| `md` | `modal deploy` |

#### Claude Code

| Alias | Command |
|---|---|
| `ccc` | `claude` |
| `cccw` | `claude -w` |
| `cccy` | `claude --dangerously-skip-permissions` |
| `cccwy` | `claude --dangerously-skip-permissions -w` |

#### Development

| Alias | Command |
|---|---|
| `c` | `code .` |
| `zrc` | `vi ~/.zshrc` |

#### Dotfiles

| Alias | Command |
|---|---|
| `dfu` | pull + `mise dotfiles apply` (sync this machine) |
| `dfs` | `mise dotfiles status` |
| `dfb` | `mise bootstrap --yes --skip-dirty` (full converge) |
| `dfa` | `mise dotfiles apply` (repo-scoped) |
| `dfc` | `cd ~/repos/dotfiles` |
| `bubu` | `mise self-update` and `mise upgrade claude` (both skip the one-day release-age hold), `mise upgrade` (global tools), `mise bootstrap packages upgrade` (formulae, casks and App Store apps); `bubu --now` makes the other tools skip it too, for an urgent fix |
| `apu` | `sudo apt update` (Linux) |
| `apg` | `sudo apt upgrade` (Linux) |

### Shell functions

| Function | Description |
|---|---|
| `gac <msg>` | `git add . && git commit -m <msg>` |
| `gnb <branch>` | Checkout main, pull, create new branch |
| `cdm` | cd to main worktree of current git repo |
| `rep [name]` | cd to `~/repos` or `~/repos/<name>` |
| `digs <topic>` | Start a background dig in the research workbench |


### Background Claude sessions

`claude --bg` starts a detached session that keeps working after the terminal or
the conversation that launched it moves on. `claude agents` lists them, `claude
attach <id>` opens one, `claude logs <id>` shows its recent output, and `claude
stop` / `claude rm` end and delete it.

The point of dispatching work this way is that the research or the build happens
in its own context, so it never crowds out the session that asked for it.

`claude-bg-dispatch` (in `base/.local/bin`) wraps the launch:

```bash
claude-bg-dispatch --repo <path|name> --name <session-name> --brief <file> [--add-dir <path>]
```

It exists because of four things that are not obvious:

- **There is no flag for the working directory.** A backgrounded session
  inherits the directory it was launched from, and `claude agents --cwd` only
  filters the listing. So the target is set by launching from it. The session
  then loads *that* directory's project instructions, not the caller's.
- **`--add-dir` is variadic**, so a prompt written after it is parsed as one
  more directory. The session comes up correctly homed and completely idle,
  which the launch line reports as `(idle — send a prompt to start)`. A `--`
  before the prompt ends the list.
- **The target must be a trusted workspace.** A directory never opened
  interactively is refused outright. Trust resolves through the containing git
  repository, so a nested repo inside a trusted one needs its own grant;
  `claude-trust-workspace <path>` gives it without the dialog.
- **The brief goes in a file.** A real brief is several paragraphs, and a
  dispatched session starts with no context beyond the brief and the target's
  own instructions, so it has to be self-contained. A file keeps all of that out
  of shell quoting. It is also why a brief must never contain a secret: it lands
  in the process arguments and in `~/.claude/jobs/<id>/state.json`.

#### Starting one

| Way in | Use it when | Cost |
|---|---|---|
| `digs <topic>` | A topic off the top of your head, from a terminal. Names the session after the topic | instant |
| `/dig <topic>` | The same, from inside a session already doing something else | two tool calls |
| `/dig-context <topic>` | The question only makes sense given what that session has been doing: what was tried, what broke, what was ruled out | as long as writing it down takes |
| `/dispatch [repo\|path] <task>` | Anything that is not a dig. Defaults to the directory the calling session is in; a bare name resolves under `~/repos` | two tool calls |

The three skills live in `skills/`; SKILLS.md carries the rule they
share about which context is worth handing over and which the dispatched session
should go and read for itself.

`/dig` is cheap because it dispatches **blind**: it looks nothing up, since the
session lands in the workbench and reads it faster than a caller can read it on
its behalf. The first version asked for a rich brief instead, and the calling
session spent nearly four minutes researching, in the one context the dispatch
existed to protect.

#### What an unattended session does

Nobody is watching a background session, which changes what it is safe for it to
decide. Launched through the skills, its brief tells it to stop at a PR rather
than merge, to assume rather than ask, and to report back when done. Worth
knowing because none of those are the defaults:

- **It will merge its own work if nothing stops it.** A repo whose instructions
  say to ship gets its PRs squash-merged by the session itself, with nobody
  having read them. One did exactly that, across two repos. The skills' briefs
  override the repo's shipping rule for this reason. `digs <topic>` sends **no
  brief at all**, so a terminal-launched dig still has that authority.
- **A question stalls it indefinitely.** There is nobody to answer, so it sits
  at `blocked` until attached. The briefs tell it to take the sensible reading
  and record the assumption instead.
- **It cannot be handed a file**, only a path to one. Anything bulky (a
  transcript, a log, a dump) goes in a file inside the target or an `--add-dir`
  directory.

Other limits, none fatal, all surprising once:

- **Session names are not unique.** Two dispatches with the same `--name` both
  succeed silently, and then neither resolves by name: `claude logs <name>`
  reports the clash and makes you use the ids.
- **Model and effort come from the settings**, not from the dispatching
  conversation. Pass `--model` to override.
- **The return channel is best-effort.** If the dispatching session has ended by
  the time the work finishes, its `SendMessage` lands nowhere. The PR is the real
  deliverable; the message is a convenience.
- **No budget ceiling.** `--max-budget-usd` applies only to `--print`, so a
  dispatched session runs until it finishes or `claude stop <id>`.
- **Exited sessions stay in the roster** until `claude rm <id>`, so the list
  accumulates. A reboot kills the processes; `claude respawn <id>` brings one
  back on the current version with its conversation intact.

Status, beyond `claude agents --json`, is in `~/.claude/jobs/<id>/state.json`:
`state`, a live one-line `detail`, tokens, cwd, and the original brief as
`intent`. A `state` of `blocked` means the session wants attention, commonly an
unsent prompt in its box, not that it has failed.

The first dispatch after a reboot starts the per-user supervisor daemon, which
adopts the background sessions already running and respawns stale ones onto the
current Claude Code version. That restarts those processes, though their
conversations survive. The daemon is spawned by the dispatching session's own
`claude` process rather than by a tool subshell, so it runs from `$HOME` with a
clean environment, and the session hosts it supervises are reparented to `init`,
which is how a fresh daemon adopts them.


### Browser automation setup

Which stack to use for what lives in `base/.agents/AGENTS.md`. This is the
one-time setup per machine.

#### Helium and Browse

Helium is the agents' browser and lives on one machine, the browser host (the
laptop). Its cask is declared there only, in the untracked
`~/.config/mise/config.local.toml` (bootstrap reads it), so other macs don't
install it and `mise packages prune` on the laptop doesn't remove it:

```toml
[bootstrap.packages]
"brew-cask:helium-browser" = "latest"
```

The same file holds the laptop's other machine-only entries; recreate them
when the laptop is set up again:

```toml
"brew-cask:openlogi" = "latest"    # Logitech HID++ device app
"brew:livekit" = "latest"          # call dev server; no macOS release binary
"brew:syncthing" = "latest"        # ~/sync; the other macs run it in Docker

[bootstrap.services.syncthing]
scope = "user"
command = "/opt/homebrew/opt/syncthing/bin/syncthing --no-browser --no-restart"
description = "Syncthing (~/sync)"
restart = "always"
```

Syncthing keeps its identity and database in
`~/Library/Application Support/Syncthing`; keep that directory when the
service changes, or the laptop becomes a new device to its peers.

The `browse` CLI comes from mise on every mac: `http:browse`, the native
binary from npm's `@opencode/browse-darwin-arm64` package. The
`@opencode/browse` package is only a Node launcher for that binary, and every
agent session runs its own `browse mcp`, so installing the binary directly
keeps Node out of each one (about 16 MB a session).
Browse updates itself hourly unless `OPENCODE_BROWSER_AUTO_UPDATE=off`, which
`.zshenv` sets so mise keeps the version. `.zshenv` also pins the relay to
port 19988 (`OPENCODE_BROWSER_PORT`), which the tunnel below depends on. On
the browser host:

1. In Helium, add the [iCloud Passwords](https://chromewebstore.google.com/detail/icloud-passwords/pejdijmoenmkgeppbflobdenhhabjlaj)
   and [Browse](https://chromewebstore.google.com/detail/mfnicocicmmlkpjnaffgihfjhdgjkdjg)
   extensions from the Chrome Web Store.
2. Add the server and pair the extension. `browse pair` prints a one-time
   code; enter it under Extensions > browse > Options > "Pair with a code".
   `browse status` should then show `Extension: connected`. Skip `browse install`:
   it also installs a global npm copy of itself next to mise's.

   ```sh
   claude mcp add -s user browse -- browse mcp
   browse pair
   ```
3. In Helium, turn on remote debugging once at `chrome://inspect/#remote-debugging`
   (for the chrome-devtools CLI below).

Claude in Chrome stays off everywhere through `CLAUDE_CODE_ENABLE_CFC=0` in the
tracked `settings.json` `env`; it overrides the machine-local "Enabled by
default" that `/chrome` writes to `~/.claude.json`. Only `claude --chrome`
beats it.

Install Helium through the cask, not by hand. Adopting a hand-installed
`Helium.app` fails from a terminal without macOS's App Management permission
(`chgrp: Operation not permitted` on every file); move the app to the Trash in
Finder and install the cask instead. The profile lives in
`~/Library/Application Support/net.imput.helium`, so nothing is lost. Never
zap `helium-browser` (Homebrew's `--zap` uninstall): the zap deletes that profile.

#### Sharing the browser with an agent-only host

One machine (the laptop) holds Helium and the relay; agents on another (the
mac mini) drive that same Helium through a reverse ssh tunnel. This isn't
Browse's documented remote setup: that one points the extension's single relay
address at the other machine, which takes the browser away from the laptop's
own agents. The agent side always talks to `http://127.0.0.1:19988` with the
token in `~/.local/share/browse/relay-token`, so the agent host gets a copy of
the laptop's token and a tunnel to the laptop's relay.

On the browser host, name the agent host (its ssh name) in an untracked file
and run `mise bootstrap`. Two launchd jobs then run. `browse-relay` keeps the
relay up, because Browse starts one only when an agent on the same machine
calls it; while another relay holds the port, it waits and takes over later.
`browse-share` holds `ssh -R 127.0.0.1:19988:127.0.0.1:19988` open and
relaunches it on failure. It first frees that port on the agent host, since a tunnel from before a sleep can
keep it bound until sshd notices (hours, without `ClientAliveInterval`).

```sh
mkdir -p ~/.config/browse-share
echo agent-host-name > ~/.config/browse-share/host
ssh agent-host-name 'umask 077; cat > ~/.local/share/browse/relay-token' < ~/.local/share/browse/relay-token
```

On the agent host, skip the extension and pairing (step 1 and `browse pair`)
and add the server with relay autostart off. Otherwise an agent that calls
Browse while the tunnel is down starts a local relay with no browser behind it,
and that relay holds the port so the tunnel can't come back:

```sh
claude mcp add-json -s user browse '{"type":"stdio","command":"browse","args":["mcp"],"env":{"OPENCODE_BROWSER_AUTOSTART":"0"}}'
```

Caveats:

- The agent host has the browser only while the laptop is awake and online.
- Keep Browse on the same version on both machines (mise upgrades each on its
  own). Never run `browse restart` on the agent host: it would restart the
  laptop's relay through the tunnel.
- If the laptop's relay token changes, copy it again.
- chrome-devtools doesn't go through the tunnel (Helium's debug port is
  random and bound to localhost); that work happens on the browser host.

#### Chrome DevTools CLI

mise installs `npm:chrome-devtools-mcp`, which ships the `chrome-devtools`
command. It is a client for one background daemon per machine that starts on
`chrome-devtools start` and runs until `chrome-devtools stop`, so nothing runs
while no one uses it. It is not registered as an MCP server: every Claude
process starts every user-scope server, and this one would sit idle in each.

```sh
chrome-devtools start --autoConnect "--userDataDir=$HOME/Library/Application Support/net.imput.helium" --usageStatistics=false --performanceCrux=false --redactNetworkHeaders --screenshotFormat=webp --screenshotMaxWidth=1280
chrome-devtools list_pages
chrome-devtools stop
```

- `--autoConnect` needs Chromium 144+ with remote debugging on (step 3 above).
  `--userDataDir` points it at Helium's profile, where it finds the running
  browser's `DevToolsActivePort`. It attaches to the Helium Browse drives, so
  both share state and there's only one window.
- `--usageStatistics=false` turns off Google's telemetry (on by default);
  `--performanceCrux=false` stops trace URLs going to Google's CrUX API;
  `--redactNetworkHeaders` keeps auth headers out of the transcript;
  `webp` at 1280 px keeps screenshots about 3-5x smaller than the PNG default.
- Always `start` first: a tool call with no daemon running silently starts one
  with the defaults, a separate headless Chrome with a throwaway profile
  (`chrome-devtools status` then shows `args=["--viaCli"]` alone).

#### Safari

Stock Safari's `/usr/bin/safaridriver` has the MCP server (`--mcp`) since
Safari 27, so no Technology Preview is needed. The MCP server is on demand,
not in user scope: every Claude process starts every user-scope server, and
this one is rarely needed. Add it for one project folder (local scope, kept in
`~/.claude.json`), from that folder:

```sh
claude mcp add-json -s local safari '{"type":"stdio","command":"/usr/bin/safaridriver","args":["--mcp"]}'
```

A running session doesn't pick up a server added this way; the next session
started in that folder does. A leftover local entry is harmless.

If a WebDriver session asks to authenticate each time, run
`safaridriver --enable` once from a local terminal (it wants the password);
it ticks "Enable Remote Automation" in Safari's Develop menu.

### Rex setup

Rex has no Homebrew cask, so it cannot go in `[bootstrap.packages]` and a fresh
mac needs these steps by hand. (The `rex` formula is Rexify, an unrelated
Perl tool. Don't install it.)

1. Install **Rex Beta.app** from Superlogical into `/Applications` (no public
   download URL to record here yet). The app bundles its own server under
   `~/Library/Application Support/com.superlogical.rex/RexServer/Versions/<n>/`
   and updates itself, so there is nothing to pin.
2. `rex skill setup` — installs the agent skill and the SessionStart hook into
   every agent it finds (Claude Code, Codex, OpenCode, Pi). Both are generated
   from `rex __internal skill` on each use, so upgrading Rex updates what agents
   are told. `rex skill status` reports what is installed.
3. `rex terminfo setup` — installs the `xterm-rex` terminfo entry and the per-host
   ssh guard. Terminals only claim `xterm-rex` once both are in place; with the
   entry alone they get `xterm-256color`. The server decides TERM at startup, so
   quit and reopen Rex afterwards (`rex server stop` alone isn't restarted by the
   app). `rex terminfo status` must then report `term: xterm-rex`; the running
   server logs its own decision (`rex server logs --all | grep "TERM decided"`).
4. `rex terminfo host install <host>` for each machine you ssh into: it compiles
   the entry there and records the host, so the guard sends it `xterm-rex`.
   Records match the destination exactly, and `tailscale ssh <host>` hands ssh
   the MagicDNS name with a trailing dot, so record that spelling as well:
   `rex terminfo host install <host>.<tailnet>.ts.net. -- -o HostKeyAlias=<host>`.

Rex owns the content of step 2, but the Claude Code hook line is tracked here so
a fresh machine has it before `rex skill setup` runs. `~/.claude/settings.json` is
a symlink into this repo, so setup edits the tracked file in place, appending its
own matcher group and leaving the existing hooks alone. When Rex changes that
line, setup will rewrite it and the diff shows up here: commit what it wrote.
`rex skill setup --dry-run` reports what it would change.

The skill files and Codex's `~/.codex/hooks.json` stay untracked, because Rex
regenerates those wholesale and tracking them would fight the tool.

What the dotfiles contribute on top:

- `dev/.ssh/config` opens with the `Include "~/.config/rex/ssh_config"` line that
  setup would add itself if the file weren't a symlink. Rex's guard is the only
  TERM handling; other TERMs reach hosts unchanged (every fleet host has
  `tmux-256color`).

`~/.config/rex/` holds Rex's state: `ssh_config`, `terminfo-hosts`, and
`init.lua` once there are keybindings to set (`rex config check` validates it,
`rex config reload` re-reads it). None of it is tracked, and neither is
`~/.terminfo`: when the entry changes, setup replaces symlinked files with plain
ones, so a tracked copy would go stale.

`rex-mic` lends this Mac's microphone to a remote Rex server, so programs there,
such as Claude Code's `/voice`, can hear you. It opens the microphone only while
a program on the remote machine records, shows a notification, and stops after
2 minutes. Any program there that can record can open it. To turn it on, put
the Rex server's address in `~/.config/rex-mic/host`. To turn it off, delete
that file and run `pkill -f 'bin/rex-mic$'`. macOS sometimes makes the silent Rex
Microphone the default input; list the microphones to use then in
`~/.config/rex-mic/inputs`, one name per line, best first. Remove the tool when Rex for Mac
can send its own microphone.

### ArtCraft Crafting Apps

The apps (PhotoCraft, FilmCraft, VectorCraft and the rest of the suite) come from
the ArtCraft Launcher, not Homebrew, and the launcher keeps them current. Each app
also has a `<app>-cli`, which is its MCP server, and on macOS that CLI ships as its
own release zip the launcher does not install. None of them is installed here on
purpose: upstream requires the CLI and the app to come from the same release, and a
CLI that trails its app fails quietly.

`craft` (in `base/.local/bin`) closes that gap per invocation. It reads the
installed app's version out of `/Applications/<App>.app` and has mise fetch exactly
that CLI, falling back to the newest release when the app isn't installed:

```sh
craft                      # the installed apps and their versions
craft filmcraft inspect    # filmcraft-cli 0.9.0 against FilmCraft 0.9.0
craft photocraft mcp --automation-read-root ~/Pictures/work
```

Being a script rather than a shell alias, it also works as an MCP server command:

```sh
claude mcp add -s user filmcraft -- craft filmcraft mcp
open -a FilmCraft --args --control 9876   # or drive the running app
claude mcp add -s user filmcraft-live -- craft filmcraft mcp --bridge 127.0.0.1:9876
```

The flag for the live app differs per app (`--bridge`, `--connect` or `--attach`),
and only WordCraft and PhotoCraft authenticate that port. The digs note
`artcraft-claude-code` has the per-app table.

What `craft` fetches does stay in mise's store, 50-100 MB per app, and a new app
release means a new copy. `craft --prune` removes all of them and their cached
downloads; the next run fetches again in a few seconds.

### MCP servers

User-scope servers live in `~/.claude.json` under `mcpServers`. That file is
machine-local and not tracked here (Claude Code rewrites it constantly, and it
holds the account identity), so each server is added per machine with
`claude mcp add`. A `mcpServers` key in the tracked `~/.claude/settings.json`
does nothing; `managedMcpServers` is the only settings key that defines
servers, and it works in enterprise-managed settings only.

The tracked route is a plugin: a plugin ships a plain `.mcp.json` at its root
(`{"mcpServers": {…}}`, same shape as above), so enabling it in
`enabledPlugins` gives every machine its servers on install. That is where the
cloudflare and resend servers come from. OAuth stays per machine either way.

```sh
claude mcp add -s user --transport http superlogical https://www.superlogical.com/rex/community-mcp
```

Superlogical is OAuth-gated, so after adding it run `/mcp` in a session on that
machine and authenticate; the tools stay behind an `authenticate` call until
you do. The token is per machine, like the config.

Umami (our self-hosted analytics) serves a read-only MCP server at `/mcp` that
takes an API key as a bearer token, no OAuth. The entry uses Umami's tailnet
node, not `analytics.alltuner.com`: that hostname is the dashboard, behind
Cloudflare Access, so the server is reachable only on the tailnet. A static `headers`
entry would put the key in plaintext in `~/.claude.json`, so the entry uses
`headersHelper` instead: `umami-mcp-headers` (in `base/.local/bin`) decrypts
`UMAMI_MCP_API_KEY` from the infrastructure repo's `fnox.toml` each time the
server connects. That needs `~/repos/infrastructure` cloned on the machine. The
server side and the key's creation are in that repo's README (`umami` section).

It is per project, not user scope: only the repos that look at site analytics
need it. A repo where everyone needs it checks in a `.mcp.json` with the entry
below under `mcpServers` (project servers load without a prompt, since
`enableAllProjectMcpServers` is on). For one machine only, add it with local
scope from the repo:

```sh
claude mcp add-json -s local umami '{"type":"http","url":"https://<umami-host>.<tailnet>.ts.net/mcp","headersHelper":"umami-mcp-headers"}'
```

Either way, a new session in that repo picks it up; a running one doesn't.

The other server worth having on every dev machine is `browse`; its entry
and setup, and the on-demand `chrome-devtools` CLI and `safari` server, are
in the browser automation sections above.

**Epidemic Sound** (music and sound effects search, downloads and voiceovers)
is per project, not user scope: only a few repos use it. Add it from the repo
that needs it (local scope, kept in `~/.claude.json`), then start a new session
there and sign in through `/mcp` (OAuth; no key to store):

```sh
claude mcp add --transport http -s local epidemic-sound https://www.epidemicsound.com/a/mcp-service/mcp
```
