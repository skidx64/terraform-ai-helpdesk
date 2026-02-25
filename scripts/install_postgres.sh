#!/usr/bin/env bash
# install_postgres.sh — bootstraps PostgreSQL 15 on Ubuntu 22.04
# Called via templatefile() so ${db_password} and ${vpc_cidr} are baked in by Terraform.
# NOTE: this file is used as a templatefile; keep all literal $ signs as $$ if needed.

set -euo pipefail
exec > /var/log/install_postgres.log 2>&1

echo "[postgres] Starting install at $(date)"

# ── Wait for apt lock ──────────────────────────────────────────────────────
while lsof /var/lib/dpkg/lock-frontend >/dev/null 2>&1; do
  echo "[postgres] Waiting for apt lock..."
  sleep 5
done

# ── System deps ────────────────────────────────────────────────────────────
apt-get update -y
apt-get install -y curl gnupg lsb-release ca-certificates

# ── Add PostgreSQL 15 repo ─────────────────────────────────────────────────
install -d /usr/share/postgresql-common/pgdg
curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc \
  | gpg --dearmor -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.gpg
echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.gpg] \
  https://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" \
  > /etc/apt/sources.list.d/pgdg.list

apt-get update -y
apt-get install -y postgresql-15

# ── Start and enable ───────────────────────────────────────────────────────
systemctl enable postgresql
systemctl start postgresql

# ── Create user and database ───────────────────────────────────────────────
sudo -u postgres psql <<SQL
DO \$\$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'helpdesk') THEN
    CREATE ROLE helpdesk WITH LOGIN PASSWORD '${db_password}';
  END IF;
END
\$\$;

CREATE DATABASE helpdesk OWNER helpdesk;
GRANT ALL PRIVILEGES ON DATABASE helpdesk TO helpdesk;
SQL

# ── Configure pg_hba.conf for VPC access ──────────────────────────────────
PG_HBA=$(find /etc/postgresql -name pg_hba.conf | head -1)
PG_CONF=$(find /etc/postgresql -name postgresql.conf | head -1)

# Allow md5 auth from VPC CIDR
if ! grep -q "${vpc_cidr}" "$PG_HBA"; then
  echo "host    helpdesk    helpdesk    ${vpc_cidr}    md5" >> "$PG_HBA"
fi

# Listen on all interfaces (SG restricts who can actually connect)
sed -i "s/#listen_addresses = 'localhost'/listen_addresses = '*'/" "$PG_CONF"

systemctl restart postgresql

echo "[postgres] Install complete at $(date)"
