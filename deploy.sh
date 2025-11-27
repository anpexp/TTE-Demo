#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$ROOT_DIR/.env"
ENV_EXAMPLE="$ROOT_DIR/.env.example"

# 1. Create .env from example if not exists
if [ ! -f "$ENV_FILE" ]; then
  if [ -f "$ENV_EXAMPLE" ]; then
    echo "Creating .env from .env.example..."
    cp "$ENV_EXAMPLE" "$ENV_FILE"
    echo "Please edit .env and set secure values (SA_PASSWORD, JWT_KEY, etc.) before running deploy."
  else
    echo ".env.example not found. Create one with required variables." >&2
    exit 1
  fi
else
  echo ".env already exists, using existing file." 
fi

# 2. Check Docker
if ! command -v docker >/dev/null 2>&1; then
  echo "Docker is not installed. Please install Docker first." >&2
  exit 1
fi

if ! docker info >/dev/null 2>&1; then
  echo "Docker daemon is not running or you don't have permissions. Start Docker or run as a user with docker access." >&2
  exit 1
fi

# 3. Build and start compose
echo "Building and starting containers..."
docker compose up -d --build

# 4. Wait for API health endpoint
API_HOST="localhost"
API_PORT=5000
HEALTH_ENDPOINT="http://$API_HOST:$API_PORT/health"

echo "Waiting for API to be healthy at $HEALTH_ENDPOINT"
for i in {1..30}; do
  if curl -fsS "$HEALTH_ENDPOINT" >/dev/null 2>&1; then
    echo "API is healthy"
    break
  fi
  echo "Waiting... ($i/30)"
  sleep 2
done

if ! curl -fsS "$HEALTH_ENDPOINT" >/dev/null 2>&1; then
  echo "API did not become healthy within expected time." >&2
  docker compose logs api --no-color | sed -n '1,200p'
  exit 1
fi

echo "Deployment finished. Access the API at http://$API_HOST:$API_PORT/"
