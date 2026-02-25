#!/usr/bin/env bash
# install_mistral.sh — installs Ollama and pulls the Mistral model

set -euo pipefail
exec > /var/log/install_mistral.log 2>&1

echo "[inference] Starting Ollama + Mistral install at $(date)"

# ── Wait for apt lock ──────────────────────────────────────────────────────
while lsof /var/lib/dpkg/lock-frontend >/dev/null 2>&1; do
  echo "[inference] Waiting for apt lock..."
  sleep 5
done

# ── System deps ────────────────────────────────────────────────────────────
apt-get update -y
apt-get install -y curl

# ── Install Ollama via official script ─────────────────────────────────────
curl -fsSL https://ollama.com/install.sh | sh

# ── Create systemd service for ollama serve ────────────────────────────────
# The official install script already creates /etc/systemd/system/ollama.service
# Override to bind on all interfaces so the app EC2 can reach it via private IP
mkdir -p /etc/systemd/system/ollama.service.d
cat > /etc/systemd/system/ollama.service.d/override.conf <<'UNIT'
[Service]
Environment="OLLAMA_HOST=0.0.0.0:11434"
UNIT

systemctl daemon-reload
systemctl enable ollama
systemctl start ollama

# ── Wait for Ollama to be ready ────────────────────────────────────────────
echo "[inference] Waiting for Ollama to start..."
for i in $(seq 1 30); do
  if curl -sf http://127.0.0.1:11434/ > /dev/null 2>&1; then
    echo "[inference] Ollama is ready"
    break
  fi
  echo "[inference] Waiting... ($i/30)"
  sleep 10
done

# ── Pull Mistral model ─────────────────────────────────────────────────────
echo "[inference] Pulling mistral model (this may take 5-10 minutes)..."
ollama pull mistral

echo "[inference] Mistral pull complete at $(date)"
echo "[inference] Available models:"
ollama list
