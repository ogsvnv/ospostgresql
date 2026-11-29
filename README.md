# OSPostgreSQL

A self-hosted PostgreSQL 18 stack for running independent application databases on one Linux host. Compose runs PostgreSQL, pgAdmin 4 and Databasus. A systemd service checks the data filesystem before starting the stack.

[Русская инструкция](README.ru.md) · [Operations and recovery](docs/operations.md) · [Architecture and roadmap](docs/architecture.md)

## Install v0.1.0

Use a Debian or Ubuntu Linux host with systemd, Docker Engine, Compose v2 with `up --wait`, Git, OpenSSL, util-linux and iproute2. Install whiptail for the SSH-friendly arrow-key menu. Run these commands on the host that will hold the databases.

```bash
git clone --branch v0.1.0 https://github.com/ogsvnv/ospostgresql.git
cd ospostgresql
bash install.sh --dry-run
sudo bash install.sh --check
sudo bash install.sh
```

Alternatively download the tagged bootstrap script and run it. It clones the same release and invokes sudo for installation.

```bash
curl -fsSLO https://raw.githubusercontent.com/ogsvnv/ospostgresql/v0.1.0/bootstrap.sh && bash bootstrap.sh
```

For unattended installation use `sudo env PROFILE=minimal ADMIN_EMAIL=dba@example.org bash install.sh --yes`. Mount the intended disk before the first installation. The installer records the filesystem it actually finds. Use a fresh, empty subdirectory on that disk. An interrupted installation preserves its configuration and secrets for inspection.

## Connect the first application

```bash
sudo ospostgresql db create inventory 15
sudo ospostgresql db info inventory
sudo ospostgresql health
```

Attach the application to the external Docker network `ospostgresql-apps`. Use host `postgres`, port 5432, database and username `inventory`. Read its password as root from `/etc/ospostgresql/secrets/app-inventory` and supply it through your application's secret store.

Forward both management interfaces from your workstation with `ssh -L 5050:127.0.0.1:5050 -L 4005:127.0.0.1:4005 user@server`. Open pgAdmin on localhost port 5050 and Databasus on localhost port 4005. Complete the backup and restore drill in the operations guide before relying on scheduled backups.
