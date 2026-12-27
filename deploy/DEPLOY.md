# Deploying javaparams to javaparams.boaglio.com

The app runs on the boaglio.com server (Ubuntu, Apache, certbot, Java 25), next to the blog and other apps, as its
own `systemd` service. The jar is built on your PC; the server only runs it.

```
 Internet ──HTTPS──▶ Apache (:443) ──HTTP──▶ Spring Boot (127.0.0.1:8086)
                                                  │
                                     /opt/javaparams/data/javaparams-db.json
```

| File | Role | Installed to |
|------|------|--------------|
| `setup-server.sh` | setup, once, as root on the server | — |
| `deploy.sh` | build, copy the jar, restart, health check (on your PC) | — |
| `javaparams.service` | systemd unit | `/etc/systemd/system/` |
| `javaparams.env` | secrets, port and JVM options | `/etc/javaparams/javaparams.env` |
| `apache/*.conf` | sites for ports 80 and 443 | `/etc/apache2/sites-available/` |

## First time

1. **DNS**: `dig +short javaparams.boaglio.com` must show the server's address.
2. **Memory**: `free -m` on the server. The app needs about 260 MB.
3. **GitHub OAuth App** (<https://github.com/settings/developers>):
   - Homepage URL: `https://javaparams.boaglio.com`
   - Authorization callback URL: `https://javaparams.boaglio.com/login/oauth2/code/github`
4. **On the server**, as root, in a clone of this repository:

   ```bash
   bash deploy/setup-server.sh              # user, service, Apache sites, certificate
   editor /etc/javaparams/javaparams.env    # GITHUB_CLIENT_ID and GITHUB_CLIENT_SECRET
   ```

   Until the first deploy the site answers 503.
5. **On your PC**: `deploy/deploy.sh`
6. **Check**: `curl https://javaparams.boaglio.com/actuator/health` says `{"status":"UP"}` (it may also list
   `groups`), then open the site and log in with GitHub.

## Updates

`deploy/deploy.sh`, on your PC. Likes are kept. After a change in `deploy/apache/` or `javaparams.service`, pull on the
server and run `setup-server.sh` again (it keeps `javaparams.env`).

The port is in two places: `SERVER_PORT` in `/etc/javaparams/javaparams.env` and `apache/javaparams.boaglio.com-le-ssl.conf`.

## Operations

```bash
systemctl status javaparams
journalctl -u javaparams -f
cp /opt/javaparams/data/javaparams-db.json ~/javaparams-db-$(date +%F).json   # backup; no need to stop the app
```

If memory is tight, lower `-Xmx192m` in `javaparams.env`, or try the native image (`build-native.sh`).
