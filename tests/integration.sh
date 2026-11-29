#!/usr/bin/env bash
# Disposable GitHub-hosted Linux runner only.
set -euo pipefail
export PROFILE=minimal
bash install.sh --yes
cli=/usr/local/bin/ospostgresql
compose=(docker compose --env-file /etc/ospostgresql/.env -f /opt/ospostgresql/compose.yaml)
secret=$(sha256sum /etc/ospostgresql/secrets/postgres)
bash install.sh --yes
[[ $(sha256sum /etc/ospostgresql/secrets/postgres) == "$secret" ]]
"$cli" config validate
"$cli" db create sample
"$cli" db create recovered
password=$(cat /etc/ospostgresql/secrets/app-sample)
client() { "${compose[@]}" exec -T -e PGPASSWORD="$password" postgres psql -h postgres -U sample -v ON_ERROR_STOP=1 "$@"; }
client -d sample -c 'create table check_data(value int); insert into check_data values(42)'
if client -d recovered -c 'select 1'; then exit 1; fi
 "$cli" user create observer sample
readonly_password=$(cat /etc/ospostgresql/secrets/app-observer)
reader() { "${compose[@]}" exec -T -e PGPASSWORD="$readonly_password" postgres psql -h postgres -U observer -d sample -Atc "$1"; }
[[ $(reader 'select value from check_data') == 42 ]]
if reader 'insert into check_data values (100)'; then exit 1; fi
"$cli" user password observer
if reader 'select 1'; then exit 1; fi
readonly_password=$(cat /etc/ospostgresql/secrets/app-observer)
[[ $(reader 'select value from check_data') == 42 ]]
archive=$("$cli" backup create sample)
"$cli" backup restore recovered "$archive"
"$cli" restart
[[ $("${compose[@]}" exec -T postgres psql -U postgres -d recovered -Atc 'select value from check_data') == 42 ]]
"$cli" stop
mv /var/lib/ospostgresql/postgres /var/lib/ospostgresql/offline
if "$cli" start; then exit 1; fi
test ! -e /var/lib/ospostgresql/postgres
mv /var/lib/ospostgresql/offline /var/lib/ospostgresql/postgres
"$cli" start
"$cli" health
bash uninstall.sh --keep-data
test -s /var/lib/ospostgresql/postgres/18/docker/global/pg_control
test -s "$archive"
test -s /etc/ospostgresql/secrets/postgres
