#!/usr/bin/env bash
# Gateway SaaS — Full Development Environment
#
# Menjalankan Redis, PostgreSQL, Go gateway core, Next.js dashboard, dan SaaS cloud.
# Semua service jalan di background via Docker Compose.
#
# Usage:
#   chmod +x scripts/dev.sh
#   ./scripts/dev.sh              # Start semua service
#   ./scripts/dev.sh --down       # Stop semua service
#   ./scripts/dev.sh --logs       # Lihat logs semua service

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

case "${1:-up}" in
  --down|down)
    echo "🛑 Stopping all services..."
    docker compose -f docker-compose.full.yml down
    echo "✅ All services stopped"
    ;;
  --logs|logs)
    echo "📋 Tailing logs..."
    docker compose -f docker-compose.full.yml logs -f
    ;;
  --build|build)
    echo "🔨 Rebuilding all services..."
    docker compose -f docker-compose.full.yml build --no-cache
    echo "✅ Rebuild complete"
    docker compose -f docker-compose.full.yml up -d
    echo "🚀 All services started"
    ;;
  up|*)
    echo "🚀 Starting Gateway SaaS development environment..."
    docker compose -f docker-compose.full.yml up -d

    echo ""
    echo "✅ All services started!"
    echo ""
    echo "  🌐 Dashboard:   http://localhost:3000"
    echo "  🔌 Core GW:     http://localhost:4000"
    echo "  ☁️  SaaS Cloud:  http://localhost:4001"
    echo "  📦 Redis:       localhost:6379"
    echo "  🗄️  PostgreSQL:  localhost:5432"
    echo ""
    echo "  Login: admin@gateway.local / password"
    echo ""
    echo "  ./scripts/dev.sh --logs   # View all logs"
    echo "  ./scripts/dev.sh --down   # Stop everything"

    # Wait a moment then show health
    sleep 3
    echo ""
    echo "🏥 Health checks:"
    curl -s http://localhost:3000/api/health 2>/dev/null || echo "  Dashboard: still starting..."
    curl -s http://localhost:4000/health 2>/dev/null || echo "  Core GW: still starting..."
    curl -s http://localhost:4001/health 2>/dev/null || echo "  SaaS Cloud: still starting..."
    ;;
esac
