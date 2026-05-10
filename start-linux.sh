#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

ALL_IMAGES_ARCHIVE="images/agrosignal-offline-images.tar.gz"
ALL_IMAGES_PART_PREFIX="images/agrosignal-offline-images.tar.gz."

require_command() {
  local command_name="$1"
  if ! command -v "$command_name" >/dev/null 2>&1; then
    echo "Не найдена команда '$command_name'. Установите Docker Engine и Docker Compose."
    exit 1
  fi
}

ensure_images_loaded() {
  local missing=0
  local image_name

  if [[ -f "$ALL_IMAGES_ARCHIVE" ]]; then
    echo "Загружаю bundled Docker-образы из $ALL_IMAGES_ARCHIVE ..."
    docker load -i "$ALL_IMAGES_ARCHIVE"
    return 0
  fi

  if compgen -G "${ALL_IMAGES_PART_PREFIX}*" >/dev/null; then
    echo "Загружаю bundled Docker-образы из частей ${ALL_IMAGES_PART_PREFIX}* ..."
    cat "${ALL_IMAGES_PART_PREFIX}"* | gzip -dc | docker load
    return 0
  fi

  for image_name in \
    "postgis/postgis:16-3.4" \
    "redis:7-alpine" \
    "agrosignal-backend:portable" \
    "agrosignal-frontend:portable"
  do
    if ! docker image inspect "$image_name" >/dev/null 2>&1; then
      missing=1
      break
    fi
  done

  if [[ "$missing" -eq 0 ]]; then
    echo "Все нужные образы уже загружены."
    return 0
  fi

  echo "Не найден архив образов: $ALL_IMAGES_ARCHIVE"
  echo "И не найдены части архива: ${ALL_IMAGES_PART_PREFIX}*"
  exit 1
}

require_command docker
docker compose version >/dev/null

ensure_images_loaded

docker compose up -d --wait --remove-orphans

echo
echo "TerraINFO запущен."
echo "Фронтенд: http://localhost:8080"
echo "API:      http://localhost:8000"
echo "Остановка: ./stop-linux.sh"
