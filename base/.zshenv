# Skip system compinit in /etc/zsh/zshrc (we run our own in .zshrc)
skip_global_compinit=1

# Startup timing: .zshrc reports if an interactive shell starts slowly
zmodload zsh/datetime 2>/dev/null && typeset -gF _shell_t0=$EPOCHREALTIME

# Ensure Homebrew-prefix/user binaries are on PATH for non-interactive shells
# (e.g. mosh, scp, launchd agents). mise installs the formulae into the prefix;
# it goes first so mise shims end up in front of it.
[[ -d /opt/homebrew/bin ]] && path=(/opt/homebrew/bin /opt/homebrew/sbin $path)
[[ -d "$HOME/bin" ]] && export PATH="$HOME/bin:$PATH"
[[ -d "$HOME/.local/bin" ]] && export PATH="$HOME/.local/bin:$PATH"
[[ -d "$HOME/.local/share/mise/shims" ]] && export PATH="$HOME/.local/share/mise/shims:$PATH"
# A git that clones new worktrees with git-sprout and runs the real git for the
# rest. SPROUT_DISABLE=1 turns it off.
[[ -x "$HOME/.local/share/git-sprout/shim/git" ]] && export PATH="$HOME/.local/share/git-sprout/shim:$PATH"

# Machine profile: macs are dev, Linux hosts are prod. Selects the mise config
# overlay (~/.config/mise/config.$MISE_ENV.toml) and the starship config.
case "$OSTYPE" in
  darwin*) export MISE_ENV=dev ;;
  *)       export MISE_ENV=prod ;;
esac

# fnox decrypts with the Syncthing-distributed age identity where present
[[ -f "$HOME/sync/secrets/keys.txt" ]] && export FNOX_AGE_KEY_FILE="$HOME/sync/secrets/keys.txt"

# expose: config lives in synced secrets (server hostname is private).
# The script falls back to ~/.config/expose.env when this is unset.
export EXPOSE_CONFIG="$HOME/sync/secrets/expose.env"

# Opt out of Cloudflare CLI telemetry. `cf` reads this too when
# CF_SEND_TELEMETRY is unset, and wrangler still runs as cf's bundler. The env
# var is the only durable place for it: wrangler owns
# ~/.config/.wrangler/metrics.json and rewrites it, so a tracked opt-out there
# gets flipped back on.
export WRANGLER_SEND_METRICS=false

# Python bytecode goes to one tree instead of a __pycache__ beside every
# source file, so repos and agent worktrees stay free of them.
export PYTHONPYCACHEPREFIX="$HOME/.cache/pycache"

# Opt out of terminal-browser usage and crash telemetry. Here, not in .zshrc:
# it opens its split panes through `rex split`, which only gets the login
# environment.
export TERMINAL_BROWSER_NO_TELEMETRY=1

# Browse updates itself hourly by reinstalling with npm, behind mise's back.
# mise owns the version (config.dev.toml), so switch the updater off.
export OPENCODE_BROWSER_AUTO_UPDATE=off
# Pin Browse's relay to 19988. Unset, it falls back to 19990-19997 when 19988
# is taken, where the browse-share tunnel (which forwards 19988) can't reach it;
# pinned, it fails loudly instead.
export OPENCODE_BROWSER_PORT=19988

# In Claude Code's shells a glob that matches nothing stays literal, as in bash.
# zsh's default aborts the whole command, which loses the output of every
# command after the glob.
[[ -n "$CLAUDECODE" ]] && setopt NO_NOMATCH
