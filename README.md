# Gateway SaaS — Open-Core Realtime Infrastructure

> Monorepo struktur: public core (MIT) + private SaaS control plane (proprietary).

```
gateway_saas/
├── gateway/          # GIT: Public — github.com/sanhaji182/gateway_realtime
│   ├── AGENTS.md     # Agent instructions untuk core open source
│   ├── backend_go/   # WebSocket gateway (Go + Redis)
│   ├── app/          # Next.js dashboard
│   ├── lib/socket/   # TypeScript SDK
│   └── ...
├── gateway_cloud/    # GIT: Private — SaaS Control Plane
│   ├── AGENTS.md     # Agent instructions untuk SaaS layer
│   ├── cloud/        # SaaS implementations (tenant, rate limit, usage)
│   ├── cmd/server/   # Cloud binary entrypoint
│   └── ...
├── AGENTS.md         # AGENT UTAMA: integrasi + workflow lintas repo
├── README.md         # File ini
├── docker-compose.full.yml  # Jalanin SEMUA service bareng
└── scripts/
    └── dev.sh        # Start full stack (Redis + PostgreSQL + Go + Next.js)
```

## Quick Start

```bash
# Development — semua service
./scripts/dev.sh

# Atau manual:
# Terminal 1: Redis + PostgreSQL
docker compose -f docker-compose.full.yml up redis postgres -d

# Terminal 2: Go Gateway Core
cd gateway/backend_go
REDIS_URL=redis://localhost:6379 JWT_SECRET=dev-secret ALLOWED_ORIGINS=* go run main.go

# Terminal 3: Next.js Dashboard
cd gateway
npm run dev

# Terminal 4 (optional): SaaS Cloud binary
cd gateway_cloud
DATABASE_URL=postgres://gateway:password@localhost:5432/gateway_cloud?sslmode=disable \
REDIS_URL=redis://localhost:6379 \
JWT_SECRET=dev-secret \
ALLOWED_ORIGINS=http://localhost:3000 \
go run ./cmd/server
```

## Repo Structure

| Repo | Visibility | License | Purpose |
|---|---|---|---|
| `gateway/` | Public | MIT | WebSocket gateway, dashboard, SDK |
| `gateway_cloud/` | Private | Proprietary | Multi-tenant SaaS, billing, rate limit |

## Agent Workflow

Lihat `AGENTS.md` untuk panduan lengkap agent yang bekerja di monorepo ini.

Rule penting:
- Agent di `gateway/` **hanya** menyentuh core open source
- Agent di `gateway_cloud/` boleh **baca** core, tapi **tidak boleh ubah**
- Agent di root bertanggung jawab untuk **integrasi** — docker compose, CI/CD, dokumentasi
