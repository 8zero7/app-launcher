#!/usr/bin/env bash
# Shared local infra. ./dev offers to run this when the file exists.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT/docker"
docker compose up -d postgres rabbitmq redis minio minio-init mailhog
