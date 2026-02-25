#!/usr/bin/env bash
# install_mongodb.sh — bootstraps MongoDB 7 on Ubuntu 22.04

set -euo pipefail
exec > /var/log/install_mongodb.log 2>&1

echo "[mongodb] Starting install at $(date)"

# ── Wait for apt lock ──────────────────────────────────────────────────────
while lsof /var/lib/dpkg/lock-frontend >/dev/null 2>&1; do
  echo "[mongodb] Waiting for apt lock..."
  sleep 5
done

# ── System deps ────────────────────────────────────────────────────────────
apt-get update -y
apt-get install -y curl gnupg

# ── Add MongoDB 7 repo ─────────────────────────────────────────────────────
curl -fsSL https://www.mongodb.org/static/pgp/server-7.0.asc \
  | gpg --dearmor -o /usr/share/keyrings/mongodb-server-7.0.gpg

echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-7.0.gpg ] \
  https://repo.mongodb.org/apt/ubuntu jammy/mongodb-org/7.0 multiverse" \
  > /etc/apt/sources.list.d/mongodb-org-7.0.list

apt-get update -y
apt-get install -y mongodb-org

# ── Configure: bind to all IPs (SG restricts access at network level) ─────
MONGOD_CONF="/etc/mongod.conf"

# Replace localhost bind with 0.0.0.0
sed -i 's/bindIp: 127.0.0.1/bindIp: 0.0.0.0/' "$MONGOD_CONF"

# ── Enable and start ───────────────────────────────────────────────────────
systemctl daemon-reload
systemctl enable mongod
systemctl start mongod

# ── Wait for mongod to become ready ───────────────────────────────────────
for i in $(seq 1 30); do
  if mongosh --quiet --eval "db.runCommand({ ping: 1 })" > /dev/null 2>&1; then
    echo "[mongodb] mongod is ready"
    break
  fi
  echo "[mongodb] Waiting for mongod... ($i/30)"
  sleep 5
done

# ── Create helpdesk database and user ─────────────────────────────────────
mongosh --quiet admin <<'EOF'
db.getSiblingDB("helpdesk").createCollection("_init");
EOF

echo "[mongodb] Install complete at $(date)"
