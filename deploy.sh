#!/usr/bin/env bash
set -euo pipefail

# GEOFlow Deployment Script
# Usage: bash deploy.sh [--prod]

PROD_MODE=false
if [[ "${1:-}" == "--prod" ]]; then
  PROD_MODE=true
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GEOFLOW_DIR="$SCRIPT_DIR/GEOFlow"
COMPOSE_FILE="$SCRIPT_DIR/docker-compose.yml"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

# --- Preflight checks ---
info "Checking prerequisites..."
command -v docker  >/dev/null 2>&1 || error "Docker is not installed. Install from https://docs.docker.com/get-docker/"
command -v git     >/dev/null 2>&1 || error "Git is not installed."
docker info        >/dev/null 2>&1 || error "Docker daemon is not running. Start it with: sudo systemctl start docker"
docker compose version >/dev/null 2>&1 || error "Docker Compose v2 is required."

# --- Clone GEOFlow if not present ---
if [[ ! -d "$GEOFLOW_DIR" ]]; then
  info "Cloning GEOFlow repository..."
  git clone https://github.com/yaojingang/GEOFlow.git "$GEOFLOW_DIR"
else
  info "GEOFlow directory already exists, pulling latest..."
  git -C "$GEOFLOW_DIR" pull origin main
fi

# --- Copy docker-compose and .env into GEOFlow directory ---
info "Copying deployment configuration..."
cp "$SCRIPT_DIR/docker-compose.yml" "$GEOFLOW_DIR/docker-compose.yml"

if [[ ! -f "$GEOFLOW_DIR/.env" ]]; then
  if [[ -f "$GEOFLOW_DIR/.env.example" ]]; then
    cp "$GEOFLOW_DIR/.env.example" "$GEOFLOW_DIR/.env"
    info "Created .env from .env.example — please review and adjust values."
  else
    cp "$SCRIPT_DIR/.env" "$GEOFLOW_DIR/.env"
    warn ".env.example not found; used template .env — REVIEW BEFORE CONTINUING."
  fi
else
  info ".env already exists, skipping copy."
fi

# --- Generate APP_KEY if not set ---
APP_KEY_VALUE=$(grep '^APP_KEY=' "$GEOFLOW_DIR/.env" | cut -d= -f2- | tr -d '"' | tr -d "'")
if [[ -z "$APP_KEY_VALUE" || "$APP_KEY_VALUE" == *"CHANGE_ME"* ]]; then
  warn "APP_KEY not set. Generating one with 'php artisan key:generate'..."
  if command -v php >/dev/null 2>&1; then
    APP_KEY=$(php -r "echo 'base64:'.base64_encode(random_bytes(32));")
    sed -i "s|^APP_KEY=.*|APP_KEY=$APP_KEY|" "$GEOFLOW_DIR/.env"
    info "APP_KEY generated and written to .env"
  else
    warn "PHP not available locally. Generate APP_KEY manually and update .env:"
    warn "  docker run --rm php:8.4-cli php -r \"echo 'base64:'.base64_encode(random_bytes(32));\""
  fi
fi

cd "$GEOFLOW_DIR"

# --- Build and start ---
info "Building Docker images..."
docker compose build

if [[ "$PROD_MODE" == "true" ]]; then
  COMPOSE_ARGS="-f docker-compose.prod.yml"
  PROFILE_ARGS="--profile scheduler"
  info "Starting in PRODUCTION mode (nginx + php-fpm)..."
else
  COMPOSE_ARGS=""
  PROFILE_ARGS="--profile scheduler"
  info "Starting in DEVELOPMENT mode (php artisan serve)..."
fi

docker compose $COMPOSE_ARGS $PROFILE_ARGS up -d

# --- Wait for app to be ready ---
info "Waiting for application to be ready..."
APP_PORT=$(grep '^APP_PORT=' "$GEOFLOW_DIR/.env" | cut -d= -f2 | tr -d '"' | tr -d "'" || echo "18080")
APP_PORT=${APP_PORT:-18080}

for i in $(seq 1 30); do
  if curl -s -o /dev/null -w "%{http_code}" "http://localhost:$APP_PORT" | grep -qE "^[23]"; then
    break
  fi
  echo -n "."
  sleep 2
done
echo ""

# --- Done ---
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN} GEOFlow deployment complete!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo -e "  Frontend : http://localhost:${APP_PORT}"
ADMIN_PATH=$(grep '^ADMIN_BASE_PATH=' "$GEOFLOW_DIR/.env" | cut -d= -f2 | tr -d '"' | tr -d "'" || echo "geo_admin")
echo -e "  Admin    : http://localhost:${APP_PORT}/${ADMIN_PATH:-geo_admin}/"
echo -e "  WebSocket: ws://localhost:$(grep '^REVERB_EXPOSE_PORT=' "$GEOFLOW_DIR/.env" | cut -d= -f2 || echo "18081")"
echo ""
echo -e "  Default login: admin / password"
echo -e "  ${RED}IMPORTANT: Change the admin password and APP_SECRET_KEY immediately!${NC}"
echo ""
echo "  To view logs:  docker compose logs -f"
echo "  To stop:       docker compose down"
