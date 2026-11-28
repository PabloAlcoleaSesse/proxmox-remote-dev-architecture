#!/usr/bin/env bash
# Create a dedicated non-root `openbot` user on devserver1 and grant POSIX ACL
# collaboration permissions on the developer's shared workspace (~/dev).
set -euo pipefail

DEV_USER="${1:-$USER}"
AGENT_USER="${2:-openbot}"
WORKSPACE_DIR="/home/${DEV_USER}/dev"

if ! id "$AGENT_USER" >/dev/null 2>&1; then
  sudo useradd -m -s /bin/bash -G users,docker "$AGENT_USER"
  echo "Created user: $AGENT_USER"
fi

sudo mkdir -p "$WORKSPACE_DIR"
sudo chown "${DEV_USER}:${DEV_USER}" "$WORKSPACE_DIR"

# Allow traversal of the developer's home directory (execute bit only)
sudo setfacl -m "u:${AGENT_USER}:x" "/home/${DEV_USER}"

# Grant read/write/execute on existing AND all newly created files in ~/dev
sudo setfacl -R -m "u:${AGENT_USER}:rwx" "$WORKSPACE_DIR"
sudo setfacl -R -d -m "u:${AGENT_USER}:rwx" "$WORKSPACE_DIR"
sudo setfacl -R -d -m "u:${DEV_USER}:rwx" "$WORKSPACE_DIR"

echo "POSIX ACLs configured for ${AGENT_USER} on ${WORKSPACE_DIR}:"
getfacl "$WORKSPACE_DIR"
echo ""
echo "Next step: add openbot-server's public key to /home/${AGENT_USER}/.ssh/authorized_keys"
