# VPS Infrastructure

A reusable single-VPS platform: clone to `/opt`, run setup, and get apps live
behind Traefik with automatic HTTPS, shared backing services (MySQL, Redis,
RabbitMQ), secured dashboards (Traefik, Portainer, RabbitMQ), monitoring, backups,
and push-to-deploy.

---

## Prerequisites

- A fresh Debian/Ubuntu VPS with root (or `sudo`) access.
- A domain you control, so you can create DNS records for the services.
- A GitHub access token (`GITHUB_TOKEN`) if this repo is private, and a GHCR
  token if you pull private images.
- Ports **80** and **443** reachable from the internet (required for Let's
  Encrypt to issue certificates).

---

## Setup

Follow these steps in order. TLS depends on DNS resolving **before** you run
setup, so step 1 comes first.

### Step 1 — Create DNS records

Point the hostnames you plan to use at the VPS's public IP (A records):

| Record | Example | Purpose |
|--------|---------|---------|
| Traefik dashboard | `traefik.example.com` | Traefik UI |
| RabbitMQ | `rabbitmq.example.com` | RabbitMQ management UI (only if you run it) |
| Each app | `api.example.com`, … | one per app you deploy |

> Portainer is **not** exposed publicly (it has root-equivalent access to the
> Docker socket) — reach it via an SSH tunnel instead, so it needs no DNS record.

Wait until they resolve (`dig +short traefik.example.com`) before continuing —
Let's Encrypt validates over HTTP against these names.

### Step 2 — Log in and clone to `/opt`

```bash
ssh user@server-ip
cd /opt
# /opt must be empty before cloning
git clone https://<GITHUB_TOKEN>@github.com/dharmvachhani/vps-infrastructure.git .
```

### Step 3 — Configure the core stack

```bash
cd /opt/server-config
cp .env.example .env
```

Edit `.env`:

| Variable | Required | Notes |
|----------|----------|-------|
| `LETSENCRYPT_EMAIL` | yes | Email for Let's Encrypt registration. |
| `TRAEFIK_DASHBOARD_HOST` | yes | Hostname from step 1. |
| `DASHBOARD_AUTH` | yes | Basic-auth for the exposed dashboards (see below). |
| `TRUSTED_IPS` | recommended | CIDR allow-list for exposed dashboards. Set to your own IP(s), e.g. `203.0.113.5/32`. Defaults to `0.0.0.0/0` (open; auth + rate-limit still apply). |
| `NEW_RELIC_LICENSE_KEY` | no | Leave blank to disable metrics. |

Generate the dashboard credentials:

```bash
htpasswd -nbB admin 'your-strong-password'
# If htpasswd is missing:  sudo apt-get install -y apache2-utils
```

Paste the output into `DASHBOARD_AUTH`, **doubling every `$`** (Compose treats a
single `$` as interpolation):

```dotenv
DASHBOARD_AUTH=admin:$$2y$$05$$abcdefghijklmnopqrstuv....
```

### Step 4 — Run the bootstrap

```bash
cd /opt/server-config
sudo bash setup.sh
```

This updates the system, installs Docker + Compose, configures the UFW firewall
(ports from `ufw.conf`, plus `ufw-docker` so Docker-published ports also obey
UFW), hardens the host (**fail2ban** for SSH brute-force + **unattended-upgrades**
for automatic security patches), renders `traefik.yml` from `traefik.yml.template`,
creates the `server-net` network, and brings up **Traefik + Portainer + New
Relic**. HTTP is redirected to HTTPS automatically, and all dashboards sit behind
an IP allow-list + rate limit + basic auth.

Verify:

```bash
docker ps                          # traefik, portainer, newrelic-infra running
docker logs traefik | grep -i acme # certificate activity, no persistent errors
```

### Step 5 — Access the dashboards

- **Traefik** — `https://<TRAEFIK_DASHBOARD_HOST>/dashboard/` (HTTPS + basic auth).
- **Portainer** — open an SSH tunnel, then browse locally:
  ```bash
  ssh -L 9000:127.0.0.1:9000 user@server-ip
  # then open http://localhost:9000 and set the admin user on first visit
  ```

> First-time certificate issuance can take a minute. If you see a browser TLS
> warning, wait and reload; check `docker logs traefik` if it persists.

### Step 6 — Authenticate to GHCR (only for private images)

```bash
echo <GHCR_TOKEN> | docker login ghcr.io -u dharmvachhani --password-stdin
```

The core platform is now running. Deploy services and apps as needed below.

---

## Deploy shared services

Each lives under `services/<name>/`. The core stack (step 4) must be up first so
`server-net` exists. Copy the env template, set credentials, then start:

```bash
cd /opt/services/mysql    && cp .env.example .env && docker compose up -d
cd /opt/services/redis    && cp .env.example .env && docker compose up -d
cd /opt/services/rabbitmq && cp .env.example .env && docker compose up -d
```

- MySQL and Redis bind to `127.0.0.1` only (reached over `server-net`).
- RabbitMQ's AMQP port is local-only; its management UI is served via Traefik at
  `RABBITMQ_HOST` behind the shared dashboard auth — set `RABBITMQ_HOST` in its
  `.env` and add the DNS record.

## Deploy an application

Scaffold from the template instead of copying by hand:

```bash
cd /opt
./server-config/scripts/new-app.sh <name> <env> <host> [container-port]
# e.g.
./server-config/scripts/new-app.sh core-backend prod api.example.com 3000
```

This creates `apps/<name>/<env>/` with a `docker-compose.yml` (correct Traefik
labels + TLS via `myresolver`), a `.env.example`, and a starter `.env`. Then:

```bash
cd apps/core-backend/prod
# edit .env: image tag, app secrets
docker compose up -d
```

Add the app's DNS record (step 1). See `apps/example/prod/` for a multi-service
reference.

## Backups

Per-service scripts write timestamped, compressed dumps to `/opt/backups/<service>/`,
keep the newest `RETENTION` (default 7), and can sync offsite. Install the nightly
schedule:

```bash
sudo /opt/server-config/scripts/install-backups.sh
```

- Run once on demand: `sudo systemctl start vps-backup.service`
- Follow logs: `journalctl -u vps-backup.service -f`
- Tune `RETENTION` / `BACKUP_ROOT` / `OFFSITE_TARGET` in the systemd service unit
  (`/etc/systemd/system/vps-backup.service`).
- Restore steps: [services/restore.md](services/restore.md).

## Deploy automation (CI/CD)

`.github/workflows/deploy.yml` deploys changed `apps/**` and `services/**` stacks
over SSH on push to `main` (or manually via workflow dispatch). Add these
repository secrets (Settings → Secrets and variables → Actions):

| Secret | Purpose |
|--------|---------|
| `SSH_HOST` | VPS hostname or IP |
| `SSH_USER` | SSH user (must be in the `docker` group) |
| `SSH_KEY` | private key authorized on the VPS |
| `DEPLOY_PATH` | repo path on the VPS, e.g. `/opt` |
| `SSH_PORT` | optional, defaults to `22` |

---

## Repository layout

```
server-config/     Core stack + bootstrap scripts (setup.sh, scripts/, systemd/)
  traefik.yml.template   Rendered to traefik.yml at deploy time (never edit the output)
services/          Shared backing services (mysql, redis, rabbitmq) + backup tooling
apps/              Application stacks; _template/ is the source for new-app.sh
.github/workflows/ CI/CD
```
