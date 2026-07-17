## Server Setup Guide

### 1. Login to the Server

Connect to your VPS using SSH.

```bash
ssh user@server-ip
```

---

### 2. Navigate to `/opt` Directory

All infrastructure and apps will live under `/opt`.

```bash
cd /opt
```

---

### 3. Clone Infrastructure Repository

Clone the repository directly into the `/opt` directory.

```bash
git clone https://<GITHUB_TOKEN>@github.com/dharmvachhani/infrastructure.git .
```

> ⚠️ Make sure the directory is empty before cloning.

---

### 4. Server Configuration Setup

Move into the server configuration directory:

```bash
cd server-config
```

Create an environment file from the example:

```bash
cp config/.env.example config/.env
```

Update the `.env` file with your server-specific values.

---

### 5. Run Server Setup Script

Execute the setup script to initialize the server configuration.

```bash
bash setup.sh
```

---

### 6. Set Up Portainer User

If you are using Portainer to manage Docker, set up a new admin user:

1. Access the Portainer web UI: `http://<server-ip>:9000`
2. Create a new admin user with your desired credentials.

---

### 7. Login to GitHub Container Registry (GHCR)

Authenticate Docker with GitHub Container Registry to pull private images.

```bash
echo <GHCR_TOKEN> | docker login ghcr.io -u dharmvachhani --password-stdin
```

---

### 8. Add Applications

Add your applications under the `apps/` directory by following the existing examples.

```bash
apps/
├── prod/
├── staging/
└── dev/
```

Each app should include its own `docker-compose.yml` and `.env` files as required.