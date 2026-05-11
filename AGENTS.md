# Gateway SaaS — Agent Instructions (Root Level)

> **Agent utama yang mengelola integrasi antar `gateway/` (open source) dan `gateway_cloud/` (private SaaS).**
>
> Baca ini sebelum mulai bekerja di monorepo ini. Setiap subfolder punya AGENTS.md sendiri —
> ini adalah layer di atasnya untuk koordinasi lintas repo.

---

## Struktur Monorepo

```
gateway_saas/                        ← ROOT: git untuk file integrasi (.gitignore abaikan subfolder)
├── AGENTS.md                        ← FILE INI — agent utama
├── README.md                        ← Overview project untuk developer
├── docker-compose.full.yml          ← Jalanin semua service (Redis + PG + Core + Cloud)
├── scripts/dev.sh                   ← Start dev environment
│
├── gateway/                         ← GIT: PUBLIC (github.com/sanhaji182/gateway_realtime)
│   ├── AGENTS.md                    ← Agent scope: core open source
│   ├── backend_go/                  ← WebSocket gateway (Go)
│   │   ├── extensions/extensions.go ← INTERFACE UNTUK SaaS (Authenticator, RateLimiter, EventHook)
│   │   ├── main.go                  ← var Ext ExtensionPoints — exported untuk cloud inject
│   │   ├── handler/                 ← ws.go, auth.go — consume extension interfaces
│   │   ├── hub/                     ← Connection registry + pub/sub logic
│   │   └── redis/                   ← Redis pub/sub subscriber
│   ├── app/                         ← Next.js App Router (dashboard + API)
│   ├── lib/socket/                  ← TypeScript WebSocket SDK
│   ├── tests/socket/                ← 28 test cases (node:test)
│   ├── components/                  ← React UI components
│   └── SaaS_ARCHITECTURE.md         ← Blueprint SaaS → baca saat integrasi
│
└── gateway_cloud/                   ← GIT: PRIVATE (proprietary)
    ├── AGENTS.md                    ← Agent scope: SaaS layer
    ├── cmd/server/main.go           ← Cloud binary — inject SaaS extensions ke core
    ├── cloud/                       ← SaaS implementations
    │   ├── api.go                   ← REST endpoints (register, usage, tenant, stripe)
    │   ├── config.go                ← Config loader (core + SaaS env)
    │   ├── db.go                    ← PostgreSQL connection pool
    │   ├── migrate.go               ← Auto-migration (tenants, usage_events)
    │   ├── ratelimit.go             ← Plan-based rate limiting (Redis token bucket)
    │   ├── tenant.go                ← Multi-tenant authenticator + PlanLimits
    │   └── usage.go                 ← UsageTracker: EventHook → batch insert
    ├── go.mod                       ← replace go-gateway => ../gateway/backend_go
    ├── Dockerfile.cloud             ← Multi-stage Go build
    └── docker-compose.prod.yml      ← PostgreSQL + Redis + gateway-cloud
```

---

## Aturan Utama Agent

### Boundary Rules (WAJIB)

1. **Agent di `gateway/`** → hanya sentuh file di `gateway/`. JANGAN sentuh `gateway_cloud/`.
2. **Agent di `gateway_cloud/`** → BOLEH baca `gateway/backend_go/extensions/` (interface), tapi JANGAN ubah kode core.
3. **Agent di ROOT** → koordinasi integrasi: docker compose, CI/CD, dokumentasi, script.

### Kapan Kerja di Root vs Subfolder

| Tugas | Kerja di |
|---|---|
| Fix bug WebSocket handler | `gateway/` |
| Tambah fitur dashboard | `gateway/` |
| Tambah interface extension baru | `gateway/` (extensions.go) |
| Implementasi tenant auth baru | `gateway_cloud/` |
| Ubah rate limit logic | `gateway_cloud/` |
| Tambah endpoint SaaS API | `gateway_cloud/` |
| Update docker compose full stack | ROOT |
| Update dokumentasi integrasi | ROOT |
| Tambah script dev/setup | ROOT |

---

## Extension Points — Jembatan Core ↔ SaaS

Interface ini ada di `gateway/backend_go/extensions/extensions.go`:

```go
type ExtensionPoints struct {
    Auth        Authenticator
    RateLimiter RateLimiter
    EventHook   EventHook
}
```

**Core tidak pernah memanggil implementasi SaaS secara langsung.**
Core meng-export `var Ext ExtensionPoints` di `main.go`. SaaS binary meng-inject implementasi sebelum memanggil `main()`:

```go
// Di gateway_cloud/cmd/server/main.go:
import "go-gateway/extensions"

func main() {
    // ... init DB, Redis ...
    
    main.Ext = extensions.ExtensionPoints{
        Auth:        cloud.TenantAuthenticator{DB: db},
        RateLimiter: cloud.PlanRateLimiter{Redis: rdb, DB: db},
        EventHook:   cloud.NewUsageTracker(db),
    }
    
    main() // Panggil core main()
}
```

**Atau** SaaS bikin binary sendiri (path saat ini) — import handler core dan inject via struct field:
```go
mux.Handle("/ws", handler.WSHandler{
    Auth: tenantAuth, RateLimiter: planLimiter, EventHook: usageTracker,
})
```

---

## Validasi Integrasi

### Sebelum Commit SaaS
```bash
# Di gateway_cloud/
go build -o gateway-cloud ./cmd/server    # Harus 0 error
```

### Sebelum Commit Core
```bash
# Di gateway/
npm run typecheck     # 0 errors
npm run lint          # 0 errors, 0 warnings
npm run test:socket   # 28/28 passed
go build -o gateway-server ./backend_go   # 0 errors
```

### Full Integration Test
```bash
# Dari ROOT
docker compose -f docker-compose.full.yml up -d    # Semua service jalan
curl http://localhost:3000/health                   # Dashboard health
curl http://localhost:4001/health                   # SaaS health
curl -X POST http://localhost:4001/api/cloud/register \
  -H "Content-Type: application/json" \
  -d '{"name":"test","email":"test@example.com"}'   # SaaS API works
```

---

## Database Schema (SaaS)

Auto-migration di `gateway_cloud/cloud/migrate.go`. Dua tabel utama:

### tenants
| Column | Type | Notes |
|---|---|---|
| id | UUID PK | gen_random_uuid() |
| name | TEXT | Nama project |
| plan | TEXT | free, pro, enterprise |
| api_key | TEXT UNIQUE | pk_... prefix |
| created_at | TIMESTAMPTZ | |

### usage_events
| Column | Type | Notes |
|---|---|---|
| id | BIGSERIAL PK | |
| tenant_id | UUID FK → tenants | |
| event_type | TEXT | connect, disconnect, subscribe, unsubscribe, publish |
| channel | TEXT | |
| payload_bytes | BIGINT | |
| created_at | TIMESTAMPTZ | |

---

## Plan Tiers

| Tier | events/min | connections | Database `plan` |
|---|---|---|---|
| Free | 100 | 5 | `free` |
| Pro | 10,000 | 1,000 | `pro` |
| Enterprise | 100,000 | 10,000 | `enterprise` |

---

## FAQ Agent

**Q: Mau tambah fitur yang butuh sentuh kedua repo — gimana?**

A: Kerjakan dari ROOT. Edit `gateway/` untuk tambah interface (jika perlu), edit `gateway_cloud/` untuk implementasi, commit terpisah.

**Q: Bisa test SaaS tanpa core?**

A: Tidak. SaaS binary import core sebagai Go module (replace directive). Pastikan `go build` di gateway_cloud/ sukses.

**Q: Cara upgrade core tanpa break SaaS?**

A: Interface di `extensions/extensions.go` adalah kontrak. Selama struct field dan method signature tidak berubah, SaaS aman. Jika tambah field opsional, SaaS bisa upgrade bertahap. Jika ubah signature, perlu koordinasi.

**Q: Di mana file `.env`?**

A: TIDAK ADA. Semua konfigurasi pakai environment variables. Copy `.env.example` dari `gateway_cloud/` untuk tau variabel yang dibutuhkan. Jangan commit `.env` ke git manapun.
