#!/bin/bash
# ABOUTME: One-command machine bootstrap: installs mise, clones the repo, and
# ABOUTME: converges. curl -fsSL <raw>/bootstrap.sh | bash

set -eu

REPO="$HOME/repos/dotfiles"

case "$(uname -s)" in
  Darwin) export MISE_ENV=dev ;;
  *)      export MISE_ENV=prod ;;
esac

command -v git >/dev/null 2>&1 || { echo "bootstrap: git is required" >&2; exit 1; }

# mise installs Homebrew formulae and casks itself, creating /opt/homebrew;
# bootstrap's own steps then need its bin on PATH.
[ "$MISE_ENV" = dev ] && export PATH="/opt/homebrew/bin:$PATH"

if ! command -v mise >/dev/null 2>&1 && [ ! -x "$HOME/.local/bin/mise" ]; then
  echo "bootstrap: installing mise"
  curl -fsSL https://mise.jdx.dev/install.sh | bash
fi
export PATH="$HOME/.local/bin:$PATH"

if [ ! -d "$REPO/.git" ]; then
  mkdir -p "$HOME/repos"
  git clone https://github.com/davidpoblador/dotfiles "$REPO"
fi

cd "$REPO"
mise trust
mise bootstrap --yes

echo "bootstrap: done — open a new shell"
