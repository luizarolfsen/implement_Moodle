#!/bin/bash
# =============================================================================
# user_data.sh — Instalação do Docker e inicialização do Moodle na EC2
# Executado automaticamente no primeiro boot da instância
# =============================================================================

set -euo pipefail
exec > /var/log/user-data.log 2>&1

echo "=== Instalando Docker ==="
dnf update -y
dnf install -y docker
systemctl enable --now docker

echo "=== Instalando Docker Compose v2 ==="
mkdir -p /usr/local/lib/docker/cli-plugins
curl -SL "https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64" \
  -o /usr/local/lib/docker/cli-plugins/docker-compose
chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

echo "=== Criando diretório do Moodle ==="
mkdir -p /opt/moodle
cd /opt/moodle

echo "=== Criando .env ==="
cat > .env <<EOF
POSTGRES_DB=${db_name}
POSTGRES_USER=${db_username}
POSTGRES_PASSWORD=${db_password}
MOODLE_DATABASE_HOST=${db_host}
MOODLE_DATABASE_PORT_NUMBER=${db_port}
MOODLE_DATABASE_NAME=${db_name}
MOODLE_DATABASE_USER=${db_username}
MOODLE_DATABASE_PASSWORD=${db_password}
MOODLE_USERNAME=admin
MOODLE_PASSWORD=Admin1234!
MOODLE_SITE_NAME=Moodle Challenge
EOF

echo "=== Criando docker-compose.yml ==="
cat > docker-compose.yml <<'COMPOSE'
services:
  moodle:
    image: bitnami/moodle:4
    restart: unless-stopped
    ports:
      - "80:8080"
    env_file:
      - .env
    volumes:
      - moodle_data:/bitnami/moodle
      - moodle_www:/bitnami/moodledata

volumes:
  moodle_data:
  moodle_www:
COMPOSE

echo "=== Subindo Moodle ==="
docker compose up -d

echo "=== Concluído ==="
