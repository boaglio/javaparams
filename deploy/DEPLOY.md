# Deploying javaparams to javaparams.boaglio.com

Target: a small **DigitalOcean Droplet (512 MB RAM)** running the app as a native
`systemd` service behind **nginx** with **Let's Encrypt** TLS. The app runs as a
tuned JVM (SerialGC, `-Xmx192m`) with a **file-based H2** database on disk, and a
**1 GB swap file** to stay within the RAM budget.

Building happens on your **dev machine**, not the server — only the jar is shipped.

```
 Internet ──HTTPS──▶ nginx (:443) ──HTTP──▶ Spring Boot (127.0.0.1:8080)
                       │                          │
                  certbot/TLS               H2 file: /opt/javaparams/data
```

## Files in this directory

| File | Role | Installed to |
|------|------|--------------|
| `setup-server.sh` | one-time server bootstrap (run as root on the Droplet) | — |
| `deploy.sh` | build locally + ship jar + restart (run on dev machine) | — |
| `javaparams.service` | systemd unit | `/etc/systemd/system/` |
| `javaparams.env` | secrets + JVM tuning | `/etc/javaparams/javaparams.env` |
| `nginx-javaparams.conf` | reverse proxy site | `/etc/nginx/sites-available/javaparams` |

## Prerequisites

- A Droplet with a public IP, Ubuntu/Debian, root SSH access.
- The domain **boaglio.com** managed somewhere you can add DNS records.
- A **GitHub OAuth App** (create/update at <https://github.com/settings/developers>):
  - Homepage URL: `https://javaparams.boaglio.com`
  - Authorization callback URL: `https://javaparams.boaglio.com/login/oauth2/code/github`

## Step 1 — DNS

Add an **A record**: `javaparams.boaglio.com` → your Droplet's public IP.
(If you use IPv6, add an `AAAA` record too.) Wait for it to resolve:

```bash
dig +short javaparams.boaglio.com
```

## Step 2 — Bootstrap the server (once)

Copy this repo (or just the `deploy/` folder) to the Droplet and run:

```bash
sudo bash deploy/setup-server.sh
```

This installs swap, Temurin 25 JRE, nginx, certbot, the `javaparams` user, and
the systemd + nginx units. Then edit the secrets:

```bash
sudo nano /etc/javaparams/javaparams.env      # set GITHUB_CLIENT_ID / _SECRET
```

## Step 3 — Deploy the jar (from your dev machine)

```bash
export GITHUB_CLIENT_ID=... GITHUB_CLIENT_SECRET=...   # only needed if tests run
./deploy/deploy.sh <droplet-ip> root
```

The app starts on `127.0.0.1:8080`, auto-creates the H2 schema, and seeds the
10-parameter catalog on first run. Redeploys preserve existing likes/votes.

## Step 4 — Enable HTTPS

```bash
sudo certbot --nginx -d javaparams.boaglio.com --redirect \
     -m boaglio@gmail.com --agree-tos
```

certbot rewrites the nginx site to serve `:443` and redirect `:80`. Renewal is
automatic via the certbot systemd timer.

## Step 5 — Verify

```bash
curl -I https://javaparams.boaglio.com/            # 200
curl  https://javaparams.boaglio.com/actuator/health
```

Open <https://javaparams.boaglio.com/> and log in with GitHub.

## Operations

```bash
sudo systemctl status javaparams        # state
sudo journalctl -u javaparams -f        # live logs
sudo systemctl restart javaparams       # restart
```

**Database** lives at `/opt/javaparams/data/javaparams.mv.db`. Back it up:

```bash
sudo systemctl stop javaparams
sudo cp /opt/javaparams/data/javaparams.mv.db ~/javaparams-backup-$(date +%F).mv.db
sudo systemctl start javaparams
```

## Memory notes (512 MB)

Idle RSS is ~260 MB with the default flags. If the box feels tight:

- Lower the heap in `javaparams.env`: `-Xmx160m` (or `-Xmx144m`).
- Disable Swagger in production (`application-prod.yaml`):
  `springdoc.api-docs.enabled=false`, `springdoc.swagger-ui.enabled=false`.
- Confirm swap is active: `swapon --show` and `free -m`.

If you later outgrow 512 MB, resize the Droplet — no config changes needed.
