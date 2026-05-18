#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# deploy.sh  —  Runs on the EC2 instance to pull images and restart containers
# Called by Jenkins with env vars: IMAGE_TAG, REGISTRY, APP_NAME
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

DEPLOY_DIR="/home/ubuntu/music-player"
cd "$DEPLOY_DIR"

echo "📦 Pulling images for tag: ${IMAGE_TAG}"

docker pull "${REGISTRY}/${APP_NAME}-backend:${IMAGE_TAG}"
docker pull "${REGISTRY}/${APP_NAME}-frontend:${IMAGE_TAG}"

echo "🔄 Updating docker-compose image references..."
export BACKEND_IMAGE="${REGISTRY}/${APP_NAME}-backend:${IMAGE_TAG}"
export FRONTEND_IMAGE="${REGISTRY}/${APP_NAME}-frontend:${IMAGE_TAG}"

echo "⬇️  Stopping old containers..."
docker compose down --remove-orphans || true

echo "⬆️  Starting new containers..."
docker compose up -d --force-recreate

echo "🧹 Removing dangling images..."
docker image prune -f

echo "✅ Deploy complete — containers running:"
docker ps --filter "name=music_"
