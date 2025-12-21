# VPS Setup (automated)

Clone this repository on a fresh Debian/Ubuntu VPS and run `sudo ./setup.sh`.

Overview:

- Installs Docker + Docker Compose
- Configures UFW firewall
- Deploys Traefik (reverse proxy + auto HTTPS), Portainer, and Netdata via Docker Compose

Quickstart:

1. Clone the repo on the VPS:

```bash
git clone <repo> /opt/vps-setup && cd /opt/vps-setup
```

2. Edit `configs/env.example` (copy to `configs/.env`) and `configs/traefik.yml.template` as needed.

   - To enable an optional global Let's Encrypt resolver, set `LETSENCRYPT_EMAIL` in `configs/.env`.
   - The deploy scripts will render `configs/traefik.yml` from `configs/traefik.yml.template` and create
     `configs/acme.json` when `LETSENCRYPT_EMAIL` is provided.

3. Run the setup script:

```bash
sudo ./setup.sh
```

After completion:

- Traefik dashboard: http://<VPS_IP>:8080
- Portainer: http://<VPS_IP>:9000
- Netdata: http://<VPS_IP>:19999

Files of interest:

- `setup.sh` - orchestrator
- `scripts/` - idempotent modules
- `configs/` - example configs for Traefik, docker-compose, UFW
