#!/usr/bin/env bash
set -euo pipefail
umask 077
src=$(dirname "$(realpath "$0")")
mode=${1:-interactive}
case $mode in interactive|--yes|--check|--dry-run) ;; *) echo 'Usage: install.sh [--yes|--check|--dry-run]' >&2; exit 2;; esac
app=${APP_DIR:-/opt/ospostgresql}
conf=${CONF_DIR:-/etc/ospostgresql}
data=${DATA_DIR:-/var/lib/ospostgresql}
ram=$(awk '/MemAvailable:/ {print int($2/1024)}' /proc/meminfo)
profile=minimal
if ((ram > 16384)); then profile=performance; elif ((ram > 4096)); then profile=balanced; fi
profile=${PROFILE:-$profile}
components=${COMPOSE_PROFILES-admin,backup}
email=${ADMIN_EMAIL:-admin@example.org}
fail() { echo "$*" >&2; exit 1; }
prompt() { local value; read -rp "$1 [$2]: " value; printf '%s' "${value:-$2}"; }
echo "$(uname -sm), $(nproc) CPU, $ram MiB available, $(. /etc/os-release; echo "$PRETTY_NAME")"
if [[ $mode == interactive ]]; then
 app=$(prompt 'Application directory' "$app"); conf=$(prompt 'Configuration directory' "$conf")
 data=$(prompt 'Data directory' "$data"); profile=$(prompt 'Profile (minimal/balanced/performance)' "$profile")
 components=$(prompt 'Components (admin,backup / admin / backup / core)' "$components")
 email=$(prompt 'pgAdmin email' "$email")
fi
backup=${BACKUP_DIR:-$data/backups}
if [[ $mode == interactive ]]; then backup=$(prompt 'Logical dump directory' "$backup"); fi
[[ $components != core ]] || components=''
case $components in admin,backup|admin|backup|'') ;; *) fail 'Invalid component selection';; esac
case $profile in minimal) mem=1g;; balanced) mem=3g;; performance) mem=6g;; *) fail 'Invalid profile';; esac
for path in "$app" "$conf" "$data" "$backup"; do
 [[ $path =~ ^/([a-zA-Z0-9._-]+/)*[a-zA-Z0-9._-]+$ && $(realpath -m "$path") == "$path" ]] || fail 'Use canonical absolute paths without spaces'
done
[[ $email =~ ^[A-Za-z0-9._+-]+@[A-Za-z0-9.-]+\.[A-Za-z]+$ ]] || fail 'Invalid admin email'
for port in "${ADMIN_PORT:-5050}" "${BACKUP_PORT:-4005}"; do
 [[ $port =~ ^[1-9][0-9]{0,4}$ ]] || fail 'Invalid port'
 (( port <= 65535 )) || fail 'Invalid port'
done
echo "Application $app | Config $conf | Storage $data | Dumps $backup | Profile $profile | Profiles $components"
parent=$data; while [[ ! -d $parent ]]; do parent=$(dirname "$parent"); done
df -h "$parent"
[[ $mode != --dry-run ]] || exit 0
for tool in docker systemctl flock findmnt openssl ss; do command -v "$tool" >/dev/null || fail "Missing $tool"; done
docker compose version; docker info >/dev/null
docker ps --format '{{.Names}} {{.Ports}}'
ss -ltn
[[ $mode != --check ]] || exit 0
(( EUID == 0 )) || fail 'Run as root'
exec 9>/run/lock/ospostgresql.install; flock 9
configure_service() {
 local link=/usr/local/bin/ospostgresql unit=/etc/systemd/system/ospostgresql.service
 if [[ -L $link ]]; then [[ $(readlink "$link") == "$app/bin/ospostgresql" ]] || fail 'CLI path conflict'
 else ln -s "$app/bin/ospostgresql" "$link"; fi
 sed "s|@DATA_DIR@|$data|g" "$src/systemd/ospostgresql.service" > "$unit"
 systemctl daemon-reload
 systemctl enable --now ospostgresql
}
if [[ -e $conf/.env ]]; then
 [[ -x $app/bin/ospostgresql && $(cat "$app/config-location") == "$conf" ]] || fail 'Incomplete installation; inspect existing directories'
 # shellcheck disable=SC1090
 source "$conf/.env"
 data=$DATA_DIR
 [[ ! -e $conf/initializing ]] || fail 'Interrupted cluster initialization: inspect before proceeding'
 if [[ ! -e $conf/first-start ]]; then
   "$app/bin/ospostgresql" start
   configure_service
   exit 0
 fi
else
for path in "$app" "$conf" "$data"; do
 [[ ! -e $path || (-d $path && -z $(find "$path" -mindepth 1 -maxdepth 1 -printf x -quit)) ]] || fail "Fresh install requires an empty directory: $path"
done
[[ ! -e /etc/systemd/system/ospostgresql.service && ! -e /usr/local/bin/ospostgresql ]] || fail 'OSPostgreSQL already installed'
if [[ $components == *admin* ]]; then [[ -z $(ss -H -ltn "sport = :${ADMIN_PORT:-5050}") ]] || fail 'pgAdmin port occupied'; fi
if [[ $components == *backup* ]]; then [[ -z $(ss -H -ltn "sport = :${BACKUP_PORT:-4005}") ]] || fail 'Databasus port occupied'; fi
install -d -m 0755 "$app"
install -d -m 0700 "$conf" "$conf/secrets" "$data" "$data/postgres" "$data/pgadmin" "$data/databasus" "$backup"
chown 5050:5050 "$data/pgadmin"
chown 999:999 "$data/postgres"
cp -r "$src/bin" "$src/compose.yaml" "$src/VERSION" "$app/"
printf '%s\n' "$conf" > "$app/config-location"
install -m 0644 "$src/config/profiles/$profile.conf" "$conf/postgresql.conf"
install -m 0644 "$src/config/servers.json" "$conf/servers.json"
openssl rand -hex 32 > "$conf/secrets/postgres"
chown 999:999 "$conf/secrets/postgres"
openssl rand -hex 32 > "$conf/secrets/pgadmin"; chown 5050:5050 "$conf/secrets/pgadmin"
openssl rand -hex 24 > "$conf/identity"; cp "$conf/identity" "$data/.ospostgresql"
findmnt -T "$data" -no TARGET,UUID,SOURCE > "$conf/filesystem"
cat > "$conf/.env" <<ENV
CONF_DIR=$conf
DATA_DIR=$data
BACKUP_DIR=$backup
ADMIN_EMAIL=$email
ADMIN_PORT=${ADMIN_PORT:-5050}
BACKUP_PORT=${BACKUP_PORT:-4005}
COMPOSE_PROFILES=$components
PG_MEMORY=$mem
ENV
touch "$conf/first-start"
fi
cmp -s "$conf/identity" "$data/.ospostgresql" || fail 'Incorrect data volume'
[[ $(findmnt -T "$data" -no TARGET,UUID,SOURCE) == "$(cat "$conf/filesystem")" ]] || fail 'Data filesystem changed'
compose=(docker compose --project-directory "$app" --env-file "$conf/.env" -f "$app/compose.yaml")
"${compose[@]}" config -q
"${compose[@]}" pull
# Consume the single first-boot authorization before Docker can initialize.
if [[ -f $conf/first-start ]]; then
 [[ -z $(find "$data/postgres" -mindepth 1 -maxdepth 1 -printf x -quit) ]] || fail 'Unexpected cluster before first start'
 mv "$conf/first-start" "$conf/initializing"
fi
"${compose[@]}" up -d --wait --wait-timeout 300 postgres
"${compose[@]}" exec -T postgres psql -X -U postgres -v ON_ERROR_STOP=1 <<'SQL'
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
REVOKE CONNECT ON DATABASE template1 FROM PUBLIC;
SQL
rm "$conf/initializing"
configure_service
echo "Ready. Admin interfaces: localhost:${ADMIN_PORT:-5050} and localhost:${BACKUP_PORT:-4005} (when enabled). Credentials: $conf/secrets"
