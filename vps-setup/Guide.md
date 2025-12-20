# Deployment Guide

This guide explains how to deploy apps using the repository layout you shared:

```
apps/
apps/xyz
apps/xyz/dev        # code or docker-compose for dev
apps/xyz/dev/landingpage   # simple static site
apps/xyz/dev/frontend       # react app
apps/xyz/dev/admin          # react app
apps/xyz/dev/backend        # nodejs api
apps/xyz/stage ...
apps/xyz/prod  ...
```

Goal: run multiple apps/environments on a single VPS behind Traefik (reverse proxy), with options to
serve static files, run React/Node apps, or expose stage apps without DNS.

---

## Prerequisites (on VPS)

- Ubuntu/Debian recommended. Run the repo `setup.sh` to install Docker, UFW, Traefik, Portainer, Netdata.
- Ensure `docker` and `docker compose` are available and `vps-net` Docker network exists (setup script handles network creation if needed).

Create network (if needed):

```bash
docker network create vps-net || true
```

---

## Key concepts

- Traefik routes to containers using Docker labels. Our `providers.docker.exposedByDefault=false`, so each service must opt-in with `traefik.enable=true` or explicit router labels.
- For dev you can bind-mount app folders into containers. For prod build images and run images only.
- TLS can be handled per-app using a resolver `myresolver` (enabled by setting `LETSENCRYPT_EMAIL` in `configs/.env`) or you can keep TLS off for stage/internal apps.

---

## Recommended approaches

1. Central stack (single compose)

- Add all apps/services to `configs/docker-compose.yml` (or extend it using multiple compose files). This keeps Traefik and apps in the same stack and network.
- Example static landing page service:

```yaml
  static-landing:
    image: nginx:stable-alpine
    restart: unless-stopped
    volumes:
      - /apps/xyz/dev/landingpage:/usr/share/nginx/html:ro
    networks:
      - vps-net
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.landing.rule=Host(`landing.xyz.dev`)"
      - "traefik.http.routers.landing.entrypoints=web"
      - "traefik.http.services.landing.loadbalancer.server.port=80"

networks:
  vps-net:
    external: true
```

React frontend example (multi-stage Dockerfile in app folder, then build in compose):

```yaml
frontend:
  build:
    context: /apps/xyz/dev/frontend
  restart: unless-stopped
  networks:
    - vps-net
  labels:
    - "traefik.enable=true"
    - "traefik.http.routers.frontend.rule=Host(`frontend.xyz.dev`)"
    - "traefik.http.routers.frontend.entrypoints=websecure"
    - "traefik.http.routers.frontend.tls=true"
    - "traefik.http.routers.frontend.tls.certresolver=myresolver"
    - "traefik.http.services.frontend.loadbalancer.server.port=80"
```     

Node backend example (listens on 3000 inside container):

```yaml
backend:
  build:
    context: /apps/xyz/dev/backend
  restart: unless-stopped
  networks:
    - vps-net
  labels:
    - "traefik.enable=true"
    - "traefik.http.routers.backend.rule=Host(`api.xyz.dev`)"
    - "traefik.http.routers.backend.entrypoints=websecure"
    - "traefik.http.routers.backend.tls=true"
    - "traefik.http.routers.backend.tls.certresolver=myresolver"
    - "traefik.http.services.backend.loadbalancer.server.port=3000"
```

2. Per-app stacks (recommended for isolation)

- Keep each app in `/apps/xyz/<env>/<app>/docker-compose.yml` and declare `vps-net` as external:

```yaml
networks:
  vps-net:
    external: true
```

- Deploy each app independently from its folder: `docker compose up -d` or via CI/CD.

---

## Stage apps without domains (options)

You said you don't want to use domains for stage. Use one of these:

- Option A — Expose host ports
  - Map container ports to host ports and allow them in UFW.
  - Access `http://VPS_IP:3100` etc.
  - Example:

```yaml
backend-stage:
  build:
    context: /apps/xyz/stage/backend
  ports:
    - "3100:3000"
  networks:
    - vps-net

frontend-stage:
  image: nginx:stable-alpine
  volumes:
    - /apps/xyz/stage/frontend:/usr/share/nginx/html:ro
  ports:
    - "3101:80"
  networks:
    - vps-net
```

Security: restrict UFW to a CIDR or specific IPs, or use SSH tunneling for private access.

- Option B — Traefik entrypoints mapped to host ports (centralized routing)

  - Add an entryPoint in `configs/traefik.yml.template` like `stage3101: address: ":3101"` and expose that port on Traefik service.
  - Label services to use `stage3101` entrypoint (no Host header required if router uses entrypoint+Path).

- Option C — SSH tunnels (no firewall changes)
  - From your local machine: `ssh -L 3101:localhost:3101 user@VPS_IP` then browse `http://localhost:3101`.

---

## Static files: recommended patterns

- Dev: mount `/apps/.../landingpage` into an `nginx` container as `:ro` for fast iteration.
- Prod: build a small container image that copies the static files at build time (immutable, faster start).

Example Dockerfile (static site):

```dockerfile
FROM nginx:stable-alpine
COPY . /usr/share/nginx/html
EXPOSE 80
```

Then either `docker build -t registry/xyz/landing:prod .` and run it in compose, or mount local folder for dev.

---

## Enabling global Let's Encrypt (optional)

- To enable the optional global ACME resolver, copy `configs/env.example` to `configs/.env` and set `LETSENCRYPT_EMAIL=you@example.com`.
- The deploy scripts will render `configs/traefik.yml` from `configs/traefik.yml.template`, create `configs/acme.json`, and start Traefik.

Note: enabling ACME will attempt to obtain certificates for hostnames you expose via Traefik routers that request a certresolver. You don't need to define a domain centrally; apps can request certs per-router with `tls.certresolver=myresolver`.

---

## Useful commands

Start central stack (repo root):

```bash
sudo ./scripts/install_docker.sh
sudo ./scripts/deploy_stack.sh
```

Start an app stack (per-app):

```bash
cd /apps/xyz/dev/frontend
docker compose up -d --build
```

Create `vps-net` if missing:

```bash
docker network create vps-net || true
```

Check logs and status:

```bash
docker compose -f configs/docker-compose.yml ps
docker compose -f configs/docker-compose.yml logs traefik --tail 200
docker logs -f <container>
sudo journalctl -u docker --no-pager --since "5 minutes ago"
```

---

## CI/CD recommendations

- Build images for prod and push to a registry. On deploy, pull images and restart service containers rather than bind-mounting source. Example pipeline steps:
  1. Build image `registry/xyz/frontend:prod`.
  2. Push to registry.
  3. On VPS: `docker compose -f configs/docker-compose.yml pull frontend && docker compose -f configs/docker-compose.yml up -d frontend`.

---

## Troubleshooting tips

- If Traefik does not route: ensure `traefik.enable=true` and service shares `vps-net`.
- If Docker compose fails: ensure Docker daemon is running: `sudo systemctl status docker`.
- If ACME fails: check `configs/traefik.yml` and Traefik logs for challenges; ensure ports 80/443 are reachable.

---

If you want, I can now:

- add example `docker-compose.yml` files under `/apps/xyz/dev/{landingpage,frontend,backend}` (dev-mode mounts + Dockerfile example), or
- add Traefik stage entrypoint example and helper script to expose ports for stage, or
- scaffold a simple CI deploy script for building and deploying per-environment.

Tell me which of the above you'd like me to add and I'll implement it into the repo.
