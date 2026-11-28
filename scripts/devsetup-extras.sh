#!/usr/bin/env bash
# Stage 2: Linuxbrew modern CLI stack, extra AI CLIs, Rust/Go dev tools, and Zsh config.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive NONINTERACTIVE=1
export PATH="$HOME/.npm-global/bin:$HOME/.local/bin:$HOME/go/bin:$HOME/.cargo/bin:/usr/local/go/bin:$PATH"

echo "== apt extras =="
sudo apt-get install -y \
  mysql-client postgresql-client libpq-dev cmake ninja-build git-lfs w3m || true

echo "== Linuxbrew =="
sudo mkdir -p /home/linuxbrew/.linuxbrew
sudo chown -R "$USER":"$USER" /home/linuxbrew
if [ ! -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"

for pkg in \
  atuin bat btop eza fzf lazygit lazydocker starship zoxide \
  zsh-autosuggestions zsh-syntax-highlighting trivy watchman \
  mongosh superfile neovim; do
  brew install "$pkg" || echo "WARN: failed brew $pkg"
done

echo "== Extra AI & Framework CLIs =="
for pkg in @google/gemini-cli @openai/codex @github/copilot @tailwindcss/cli; do
  npm i -g "$pkg" || echo "WARN: failed npm $pkg"
done

echo "== Rust components & tools =="
# shellcheck disable=SC1091
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
rustup component add clippy rustfmt rust-analyzer
for crate in cargo-deny cargo-watch; do
  cargo install --locked "$crate" || echo "WARN: failed cargo $crate"
done

echo "== Go tools =="
go install golang.org/x/tools/gopls@latest || true

grep -q linuxbrew ~/.profile || echo 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"' >> ~/.profile
echo "== Done (copy configs/zshrc.example to ~/.zshrc for interactive Zsh) =="
