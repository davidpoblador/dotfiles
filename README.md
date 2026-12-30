# Dotfiles

Personal dotfiles managed with [mise](https://mise.jdx.dev/) (`mise bootstrap` + `[dotfiles]`).

## Repo structure

| Path | What |
|---|---|
| `base/` | Dotfiles for **every** machine, mirroring their paths under `~` (`symlink-each` entries in `mise.toml`, one per subtree: each file is individually symlinked, unmanaged files coexist) |
| `dev/` | Dotfiles deployed to **dev machines (macs) only**, via per-directory entries in `mise.dev.toml` |
| `mise.toml` | Bootstrap config for all machines: dotfiles mapping, repos, macOS defaults, launchd/systemd units, the imperative bootstrap task |
| `mise.dev.toml` | Dev-only additions, loaded when `MISE_ENV=dev`: brew/cask/mas packages, dev dotfile trees |
| `bootstrap.sh` | curl-able one-command machine setup |

## Fresh machine setup

One command on any machine (installs mise, clones the repo, and converges
everything, login shell included):

```bash
curl -fsSL https://raw.githubusercontent.com/davidpoblador/dotfiles/main/bootstrap.sh | bash
```

It deploys configs as symlinks into the repo, installs all packages and mise
tools, seeds atuin with any pre-existing shell history, and installs the
`alltuner` CLI from the private `alltuner/infrastructure` repo (requires SSH
access to GitHub from the machine).

Platform notes:

- **macOS**: sign in to the App Store first (`mas` cannot accept first-time
  licenses non-interactively). To mosh into the Mac, the bootstrap task allows
  `mosh-server` through the application firewall automatically, using the
  resolved binary path since formula upgrades invalidate path-bound rules; it
  needs sudo, so run `mise bootstrap --only task` interactively once if mosh
  connections fail after a mosh upgrade.
- **Linux**: system packages (zsh, mosh, keychain) come from apt via
  `[bootstrap.packages]` — expect one sudo prompt. The bootstrap task enables
  systemd lingering so the maintenance timer runs unattended. Afterwards, log
  out fully and reconnect so the login shell change takes effect (with SSH
  multiplexing, close the shared connection first: `ssh -O exit <host>`).

## Day-to-day usage

```bash
dfu    # sync this machine: pull + apply (pull alone deploys edits; apply covers new/removed files)
       # (dfb also pulls the repo first: it manages itself via [bootstrap.repos];
       #  a dirty checkout is skipped, not pulled, so commit or discard first)
dfs    # what would change (dotfiles status)
dfb    # full converge: packages, defaults, services, tools
dfc    # cd into the repo
dfa    # dotfiles apply only
bubu   # daily upgrade by hand: mise, its tools, brew formulae, casks and App Store apps (apu/apg on Linux)
zbench # time shell startup, with a zprof breakdown
```

mise and its tools update themselves through mise's `tool-update` service.
Brew formulae and antidote update daily via launchd/systemd timers running
`dotfiles-maintain`.

On macs, `disk-upkeep` keeps the disk from filling (`disk-upkeep --dry-run`
shows what would go):

- daily: adds free space and folder sizes to
  `~/.local/state/disk-upkeep/sizes.tsv`, and sends a mail with `selfmail` when
  free space goes under 60 GB or falls more than 20 GB since the last entry
- weekly: runs `mise prune` and `worktree-sweep`, and sends a mail when one
  fails

Its log is `~/Library/Logs/disk-upkeep.log`. It leaves `/tmp` alone: macOS
deletes files there that nobody used for more than 3 days
(`/usr/libexec/tmp_cleaner`, every midnight).

### Managing files

- **Edit** a managed file: just edit it (live file and repo file are the same
  thing through the symlink), commit via PR, `git pull` on the other machines.
- **Add** a file: place it under `base/` (all machines) or `dev/` (macs),
  mirroring its path relative to `~`, then run `dfa`.
- **Remove** a file: delete it from the tree and remove the leftover symlink
  from `~` yourself (there is no state database).
- **Add a mac package**: check on [formulae.brew.sh](https://formulae.brew.sh)
  whether it is a formula or a cask, then
  `mise bootstrap packages use brew:<name>` (or `brew-cask:`). It writes the
  entry and installs in one step. mise installs both without the `brew`
  command, which the macs no longer need.
- **Add a tool**: pin it in `base/.config/mise/config.toml` (all machines) or
  `config.dev.toml` (macs).

Two rules that bite: new scripts need `chmod +x` before committing (systemd
fails with 203/EXEC otherwise), and `mise dotfiles apply` must only run from
`~/repos/dotfiles` — never from a worktree, or every symlink bakes the
worktree path.

## What's managed

| Path | What |
|---|---|
| `.zshrc`, `.zsh_plugins.txt` | Shell config, plugins (antidote + zsh-defer) |
| `.config/mise/config.toml` | Global tools: bun, go, uv, ripgrep, etc. (+ `config.dev.toml`: rust, ruff, claude, …) |
| `.config/starship-{dev,prod}.toml` | Prompt (per profile) |
| `.config/tmux/` | Terminal multiplexer |
| `.config/git/`, `.gitignore_global` | Git config |
| `.config/gh/` | GitHub CLI |
| `.config/bat/`, `.config/lazygit/` | CLI tools |
| `.claude/` | Claude Code settings and hooks |
| `.codex/rules/shared.rules` (dev) | Codex allow rules, the same narrow commands Claude Code allows (rendered as a regular file, since Codex skips symlinked rules); `tools/check_agent_rules.py` keeps them in step at commit time |
| `.codex/config.toml` | Shared sandbox, approval, and network settings (+ dev: the queue-lock and uv cache directories sandboxed commands may write), merged with machine-local Codex state |
| `.agents/` | Shared `AGENTS.md` for every agent, `CLAUDE.md` (imports it, adds the Claude Code-only sections), and the generated cross-agent skills mirror |
| `.ssh/` | SSH config (no keys) |
| `.config/vim/vimrc` | Vim config |

## Tools

The full inventory (brew formulae, casks, App Store apps, mise tools, zsh
plugins, aliases and functions) lives in [TOOLS.md](TOOLS.md). Declarations:
packages in `mise.dev.toml`, tools in `base/.config/mise/config.toml`
(+ `config.dev.toml` for dev-only), zsh plugins in `base/.zsh_plugins.txt`.


## Secrets

[fnox](https://fnox.jdx.dev) manages secrets on dev machines (macs): age-encrypted values
live inline in each project's `fnox.toml` (safe to commit), decrypted
with the Syncthing-distributed identity at `~/sync/secrets/keys.txt`
(`FNOX_AGE_KEY_FILE`, exported by `.zshenv` where the key exists). The daemon
caches resolved values in memory; shell integration loads project `fnox.toml`
secrets on `cd`.

```bash
fnox set NAME                # encrypt into ./fnox.toml (prompts; or pipe the value in)
fnox get NAME                # decrypt one value
fnox list                    # names only; add --values to decrypt all
fnox exec -- cmd args        # run a command with all secrets in its env
fnox edit -g                 # edit the global config with decrypted values
fnox reencrypt -p age        # after changing recipients
fnox daemon status|clear     # in-memory cache (auto-starts; clears on config change)
```

Secrets go in the project's `fnox.toml`, next to the code; the shell hook loads
them on `cd` and unloads on leave. The global config is exported into every
shell, so code would silently depend on anything put there: keep it to
machine-level config (`[providers.age]`, `[daemon]`, and the `atuin` profile,
which no shell exports; below). To share a key between projects, copy it by piping, from the target
repo: `(cd ~/repos/source && fnox get NAME) | fnox set NAME`. Never pass the
value as an argument: it lands in shell history and process listings.

### atuin sync

Shell history syncs through a self-hosted atuin server on the tailnet (the
`garrisson` stack in the infrastructure repo). Its address, the account
password and the shared encryption key sit in fnox's `atuin` profile, which no
shell exports. `mise dotfiles apply` writes the address into the rendered
`~/.config/atuin/config.toml`. The other two names are the ones `atuin login`
reads, so a machine joins with:

```bash
atuin store verify                                  # local records readable with this machine's key
fnox -P atuin exec -- sh -c 'atuin store rekey "$ATUIN_ENCRYPTION_KEY"'
atuin store verify                                  # now readable with the shared key
fnox -P atuin exec -- atuin login -u dpoblador
atuin sync
```

`rekey` re-encrypts the machine's existing history under the shared key so it
uploads instead of being stranded; atuin warns it can lose data, so copy
`~/.local/share/atuin` first. Every machine's own key differs, so skipping it
leaves that history unreadable everywhere else. The key came from lemon, whose
history needed no rekey.

## Agent skills

`[skills]` in `base/.config/mise/config.dev.toml` declares every agent skill:
the ones written here (`skills/`) and the ones fetched from GitHub. mise links
them into `~/.claude/skills` for Claude Code and `~/.agents/skills` for Codex,
Gemini CLI, opencode and pi. Plugins in `base/.claude/settings.json` remain
only where Claude Code needs more than a skill: an MCP server, a language
server or hooks. The inventory is in [SKILLS.md](SKILLS.md).

## Profiles

The machine profile follows the OS: macs are `dev`, Linux hosts are `prod`.
`.zshenv` exports `MISE_ENV` accordingly, which selects the mise tool overlay
(`~/.config/mise/config.dev.toml`) and the starship config
(`starship-dev.toml` / `starship-prod.toml`). Dev-only configs live in the
`dev/` tree, declared only in `mise.dev.toml`.

## Platform support

- **macOS**: Full dev environment with Homebrew packages, App Store apps, casks, fonts
- **Linux**: Production config with zsh, starship, and the full base mise toolset

## Wallpaper sync (macOS)

Keeps desktop wallpapers consistent across Macs via a Syncthing-backed
folder. Pairs each attached display with the file whose aspect ratio is
closest to the display's native aspect, using `--scale=fill` (preserve
aspect, cover screen, crop overflow).

### Setup

1. Share `~/sync/exchange/wallpapers/` across your Macs with Syncthing.
   The bootstrap task creates it and symlinks `~/Pictures/wallpapers` to it
   for easy Finder access.
2. Drop image files in `~/Pictures/wallpapers`. Any `.png`/`.jpg`/`.jpeg`/
   `.heic`/`.tiff` works. Empty folder = script noops.
3. On each Mac:

   ```bash
   ~/.local/bin/wallpaper-sync            # dry-run: shows plan
   ~/.local/bin/wallpaper-sync --apply    # actually set wallpapers
   ```

The script is idempotent — re-running it does nothing if every display is
already on the picked file.

### Suggested files to keep in the folder

The matcher only needs aspect-ratio coverage; resolutions just need to be
big enough to render sharply when scaled/cropped to the target display.

| Aspect | Covers | Suggested min resolution |
|---|---|---|
| 1.778 (16:9) | Every modern external 4K/5K/6K monitor, most TVs | 5120×2880 |
| ~1.54 | All notched MacBooks (14"/16" MBP, M2+ MBA) | 3456×2234 |
| 2.389 (21:9) | Ultrawides (optional) | 3440×1440 |
| 1.6 (16:10) | Pre-notch MBPs, M1 MBA (optional) | 2560×1600 |

Naming convention in this repo: `WIDTHxHEIGHT.ext` (e.g. `5120x2880.png`).
Not required — the script reads actual image dimensions via `sips` — but
makes the folder self-documenting.

### Requirements

- `bun` in `PATH`. Dependencies (`wallpaper`, `systeminformation`) are
  auto-installed to bun's global cache on first run (needs network once).
- macOS. Linux/Windows aren't targets.
