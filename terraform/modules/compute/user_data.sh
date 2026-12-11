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

echo "=== Criando Dockerfile ==="
cat > Dockerfile <<'DOCKERFILE'
FROM php:8.1-apache

RUN apt-get update && apt-get install -y --no-install-recommends \
    pkg-config libonig-dev libzip-dev libicu-dev libpq-dev \
    libpng-dev libjpeg-dev libsodium-dev libxml2-dev \
    libcurl4-openssl-dev curl unzip git \
    && rm -rf /var/lib/apt/lists/*

RUN docker-php-ext-configure gd --with-jpeg

RUN docker-php-ext-install \
    mbstring curl zip simplexml intl \
    pdo_pgsql pgsql gd opcache sodium

RUN { \
    echo 'max_input_vars=5000'; \
    echo 'post_max_size=128M'; \
    echo 'upload_max_filesize=128M'; \
    echo 'memory_limit=256M'; \
    echo 'max_execution_time=300'; \
} > /usr/local/etc/php/conf.d/moodle-recommended.ini

RUN curl -fsSL \
    "https://download.moodle.org/download.php/direct/stable401/moodle-latest-401.tgz" \
    -o /tmp/moodle.tgz \
    && tar -xzf /tmp/moodle.tgz -C /tmp \
    && cp -r /tmp/moodle/. /var/www/html/ \
    && rm -rf /tmp/moodle.tgz /tmp/moodle \
    && chown -R www-data:www-data /var/www/html

RUN mkdir -p /var/moodledata \
    && chown -R www-data:www-data /var/moodledata \
    && chmod 0770 /var/moodledata

RUN ln -s /var/moodledata /var/www/moodledata
RUN a2enmod rewrite

EXPOSE 80
DOCKERFILE

echo "=== Criando docker-compose.yml ==="
cat > docker-compose.yml <<'COMPOSE'
services:
  moodle:
    build: .
    restart: unless-stopped
    ports:
      - "80:80"
    env_file:
      - .env
    volumes:
      - moodle_data:/var/www/html
      - moodle_www:/var/moodledata

volumes:
  moodle_data:
  moodle_www:
COMPOSE

echo "=== Buildando e subindo Moodle ==="
docker build -t moodle-local .
docker run -d \
  --name moodle \
  --restart unless-stopped \
  -p 80:80 \
  --env-file .env \
  -v moodle_data:/var/www/html \
  -v moodle_www:/var/moodledata \
  moodle-local

echo "=== Concluido ==="

# TODO: Considere adicionar um health check após o docker run para garantir que o Moodle subiu corretamente.
