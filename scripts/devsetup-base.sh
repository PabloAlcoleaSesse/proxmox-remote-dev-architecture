#!/usr/bin/env bash
# Stage 1: Base packages, Docker, Node 22, Python (uv), Go, Rust, and core AI CLIs.
# Run on a fresh Ubuntu 24.04 LTS KVM VM as your non-root developer user with sudo privileges.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "== apt base =="
sudo apt-get update -y
sudo apt-get install -y \
  acl build-essential pkg-config libssl-dev zsh ripgrep fd-find unzip zip htop ncdu \
  python3-pip python3-venv python3-dev sqlite3 ca-certificates gnupg lsof net-tools \
  neovim ufw tmux mosh docker.io docker-compose-v2 postgresql gh

sudo ln -sf /usr/bin/fdfind /usr/local/bin/fd
sudo usermod -aG docker "$USER"
sudo systemctl enable --now docker postgresql

echo "== Node.js 22 =="
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt-get install -y nodejs
sudo corepack enable
mkdir -p ~/.npm-global && npm config set prefix ~/.npm-global

PATH_LINE='export PATH="$HOME/.npm-global/bin:$HOME/.local/bin:$HOME/go/bin:$HOME/.cargo/bin:/usr/local/go/bin:$PATH"'
grep -q 'npm-global' ~/.profile || echo "$PATH_LINE" >> ~/.profile
grep -q 'npm-global' ~/.bashrc  || echo "$PATH_LINE" >> ~/.bashrc
export PATH="$HOME/.npm-global/bin:$HOME/.local/bin:$PATH"

npm i -g pnpm bun typescript tsx @anthropic-ai/claude-code

echo "== uv (Python) =="
curl -LsSf https://astral.sh/uv/install.sh | sh

echo "== Go =="
GOV=$(curl -fsSL 'https://go.dev/VERSION?m=text' | head -1)
curl -fsSL "https://go.dev/dl/${GOV}.linux-amd64.tar.gz" | sudo tar -C /usr/local -xz

echo "== Rust =="
curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal

echo "== Workspace & Tailscale operator =="
mkdir -p ~/dev ~/workspace ~/agents
if command -v tailscale >/dev/null 2>&1; then
  sudo tailscale set --operator="$USER"
fi

echo "== Enabling systemd lingering (for Rex persistent terminals) =="
sudo loginctl enable-linger "$USER" || true

echo "== Done =="
