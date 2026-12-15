# VPS Infrastructure: Self-Hosted Docker Stack with Automated Server Setup

A reusable Docker Compose toolkit for VPS hosting and self-hosting. Bootstrap a
Linux server, route applications through Traefik with HTTPS, run shared services,
and automate backups and deployments.

## What this repository provides

- Automated Ubuntu/Debian VPS setup, Docker installation, firewall rules, and
  basic host hardening.
- A Traefik reverse proxy with automatic HTTPS through Let's Encrypt.
- Reusable application and shared-service Docker Compose examples.
- MySQL, Redis, and RabbitMQ examples with environment-based credentials.
- Optional host and container monitoring through the included New Relic
  infrastructure agent.
- Scheduled database backups with optional offsite synchronization.
- An optional GitHub Actions workflow for deploying changed stacks over SSH.

## Architecture

```mermaid
flowchart LR
    Internet -->|80/443| Proxy[Traefik reverse proxy]
    Proxy --> Apps[Application containers]
    Proxy --> Dashboards[Protected service dashboards]
    Apps --> Services[MySQL / Redis / RabbitMQ]
    Host[VPS host] --> Proxy
    Host --> Backups[Scheduled backups]
    CI[GitHub Actions] -->|SSH deploy| Host
```

Applications and shared services join the external `server-net` Docker network.
Only Traefik publishes public web ports. Database ports in the examples bind to
loopback on the VPS.

## Quick start: Docker Compose VPS setup

### Requirements

- A fresh, supported Ubuntu or Debian VPS with root or `sudo` access.
- A domain you control, with DNS records pointing at the server.
- Inbound TCP ports 80 and 443 for HTTP and HTTPS.
- An SSH client and Git on your local machine.

### 1. Clone the repository

```bash
ssh user@server-ip
cd /opt
git clone https://github.com/dharmvachhani/vps-infrastructure.git
cd vps-infrastructure/server-config
```

### 2. Configure the VPS stack

```bash
cp .env.example .env
```

Set `LETSENCRYPT_EMAIL`, `TRAEFIK_DASHBOARD_HOST`, and a strong
`DASHBOARD_AUTH` value in `.env`. Generate the basic-auth hash with
`htpasswd -nbB admin` and double each `$` in the resulting hash when placing it
in the Compose environment file. Set `TRUSTED_IPS` to the CIDR ranges allowed
to access dashboards before exposing the server; the example default allows
all IPv4 addresses and relies on authentication.

Create DNS A records for the dashboard hostname and each application hostname,
then run setup:

```bash
sudo bash setup.sh
```

The setup script installs Docker, configures the firewall, applies basic host
hardening, creates `server-net`, and starts Traefik, local-only Portainer, and
the optional New Relic infrastructure agent. Set `NEW_RELIC_LICENSE_KEY` in
`.env` to enable monitoring. Review the scripts before running them on a
server: bootstrap changes system packages, firewall rules, and service
configuration.

### 3. Deploy an application

Scaffold an application directory from the reusable template:

```bash
cd /opt/vps-infrastructure
./server-config/scripts/new-app.sh web dev web.example.com 80
```

Update the generated `.env` with the image and variables required by your
application, then start the stack:

```bash
cd apps/web/dev
docker compose up -d
```

The generated Compose file uses `APP_IMAGE` from `.env`. Use a trusted image and
prefer a fixed version tag or digest over a moving tag. The included
[`apps/example/demo/`](apps/example/demo/) stack demonstrates several public
sample images and Traefik routes; replace its hostnames and images before use.

### 4. Start optional shared services

Copy each service's environment template, set unique strong passwords, and
start only the services you need:

```bash
cd /opt/vps-infrastructure/services/mysql
cp .env.example .env
docker compose up -d
```

Repeat for `services/redis` and `services/rabbitmq`. Database ports are bound
to `127.0.0.1`; connect from other containers over `server-net`. RabbitMQ's
management UI is routed through Traefik and should have a DNS record and
restricted dashboard access.

### 5. Configure backups

Install the included nightly systemd timer:

```bash
sudo /opt/vps-infrastructure/server-config/scripts/install-backups.sh
```

Backups are written to `/opt/backups` by default. See
[`services/restore.md`](services/restore.md) for restore steps and configure
offsite storage for disaster recovery.

## Automated deployments with GitHub Actions

The optional [deployment workflow](.github/workflows/deploy.yml) deploys
changed application and service stacks after pushes to `main`. It can also
deploy one stack manually, but only when run from `main`.

Configure these Actions secrets:

| Secret | Purpose |
| --- | --- |
| `SSH_HOST` | VPS hostname or IP address |
| `SSH_USER` | SSH account with permission to run Docker |
| `SSH_KEY` | Private key authorized for that account |
| `SSH_KNOWN_HOSTS` | Verified host-key lines for the VPS |
| `DEPLOY_PATH` | Absolute repository path on the VPS, such as `/opt/vps-infrastructure` |
| `SSH_PORT` | Optional SSH port; defaults to `22` |

Obtain the server host key through a trusted channel and verify its fingerprint
before saving it as `SSH_KNOWN_HOSTS`. Do not trust an unverified key collected
by the CI runner. Configure branch protection and, if desired, required
reviewers for the `production` GitHub Actions environment before enabling
deployment secrets.

## Repository layout

```text
server-config/     VPS bootstrap, Traefik stack, and systemd backup timer
apps/              Application Compose template and example
services/          Shared service examples and backup tooling
.github/workflows/ Optional GitHub Actions deployment workflow
```

## Security notes

- Treat every `.env` file as secret material; commit only `.env.example` files.
- The Docker socket grants host-level control. Keep the proxy's socket mount
  read-only and do not expose management interfaces publicly without strong
  access controls.
- Review image provenance, pin image versions or digests, and update them
  deliberately.
- Restrict dashboard access with `TRUSTED_IPS` and strong authentication.
- Test restores and keep at least one backup copy off the VPS.
- See [`SECURITY.md`](SECURITY.md) for reporting security issues.

## Contributing

Bug reports and improvements are welcome. See [`CONTRIBUTING.md`](CONTRIBUTING.md)
for local validation and pull request guidance.
