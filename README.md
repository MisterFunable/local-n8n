# n8n Docker Compose (local + ngrok)

Run n8n locally with Docker and keep your data. This setup is built for local machines that can’t open inbound ports, so it uses an ngrok tunnel for public webhooks. There’s also a Traefik example for production, but it’s not the default.

> Heads up: The default `compose.yaml` is meant for local use behind ngrok. `compose.yaml.bkp` shows a Traefik + HTTPS example for real servers.

## What’s included
- `compose.yaml` – Local setup. UI binds to `127.0.0.1:5678`.
- `compose.yaml.bkp` – Example Traefik setup with automatic TLS (ACME). Optional.
- `local-files/` – Mounted at `/files` inside n8n for easy import/export.

## Requirements
- Docker and Docker Compose
- A free ngrok account (the tunnel itself runs in Docker, so there is nothing else to install)

## Quick start (local with ngrok)
1) In the [ngrok dashboard](https://dashboard.ngrok.com), copy your authtoken and your free static domain.

2) Create your settings file and fill it in:
```bash
cp env.example .env
```
For the domain `your-ngrok-subdomain.ngrok-free.dev`, set:
```bash
SUBDOMAIN=your-ngrok-subdomain
DOMAIN_NAME=ngrok-free.dev
NGROK_AUTHTOKEN=your-token
GENERIC_TIMEZONE=Europe/Berlin
```
`compose.yaml` builds `N8N_HOST` and `WEBHOOK_URL` from these, so you do not need to edit it.

3) Start n8n and the tunnel, then open the UI:
```bash
make up
open http://127.0.0.1:5678
```

After changing `.env`, run `make restart`. The tunnel's request log is at http://127.0.0.1:4040.

## Updating n8n
The n8n and ngrok versions are pinned in `compose.yaml`. Back up first, then change the versions and update:
```bash
make down
make backup
make update
```
This setup is on the 1.x line, which still gets fixes. n8n 2 and 3 change how some workflows run. Before you move up, open **Settings > Migration Report** in n8n and read the [2.0](https://docs.n8n.io/changelog/v20-breaking-changes.md) and [3.0](https://docs.n8n.io/changelog/v30-breaking-changes.md) lists of breaking changes. Move one major version at a time.

## Useful commands
```bash
# Start / Stop / Restart
make up
make down
make restart

# Logs and status
make logs
make ps

# Shell into the container (bash or sh)
make shell

# Copy a file into the container
make copy SRC=./local-files/sample.json DEST=/files/

# Backup / Restore the n8n data volume (run make down first)
make backup
make restore FILE=n8n_data_YYYY-mm-dd_HHMMSS.tar.gz
```

Both stop with a message while n8n is running. A backup holds your encryption key and saved credentials, so anyone with the file can read them: it is readable only by you and ignored by git, but keep it off shared drives.

## Environment and config
- `GENERIC_TIMEZONE` sets the container timezone (used by Cron and scheduling).
- `SUBDOMAIN` and `DOMAIN_NAME` form the public address, which `N8N_HOST`, `WEBHOOK_URL` and the tunnel use.
- `NGROK_AUTHTOKEN` connects the tunnel to your ngrok account.

Traefik example (optional): If you have a domain and a real server, fill out `DOMAIN_NAME` and `SUBDOMAIN` in `.env`, add `SSL_EMAIL`, then run with the Traefik compose file:
```bash
docker compose -f compose.yaml.bkp --env-file .env up -d
```

## Before you open the tunnel
The tunnel puts the whole n8n sign-in page on the internet, not only the webhooks.
- Create the owner account at http://127.0.0.1:5678 right after the first `make up`. Until you do, anyone who finds the address can create it.
- Use a long password and turn on two-factor sign-in under **Settings > Personal**.
- Give webhooks that change something an authentication method in the Webhook node.
- Run `make down` when you do not need the tunnel.

## Troubleshooting
- Webhooks return 404 or don’t trigger: make sure `SUBDOMAIN` and `DOMAIN_NAME` match your ngrok domain, and check the tunnel with `make logs`.
- TLS issues (Traefik example): check DNS for `SUBDOMAIN.DOMAIN_NAME` and that ports 80/443 are reachable.
- Permissions: this setup enforces secure settings file permissions with `N8N_ENFORCE_SETTINGS_FILE_PERMISSIONS=true`.

## Credits
- Based on the official docs: https://docs.n8n.io/hosting/installation/server-setups/docker-compose/
- Handy article for local/ngrok: https://medium.com/@funable/running-n8n-locally-with-ngrok-734af69e1530
