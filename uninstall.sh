#!/usr/bin/env bash
set -euo pipefail
[[ ${1:-} == --keep-data ]] || { echo 'Usage: sudo bash uninstall.sh --keep-data'; exit 2; }
(( EUID == 0 ))
link=/usr/local/bin/ospostgresql
[[ -L $link ]]
cli=$(realpath "$link")
app=$(dirname "$(dirname "$cli")")
[[ $cli == "$app/bin/ospostgresql" && -f $app/config-location ]]
conf=$(cat "$app/config-location")
[[ -f $conf/identity && -f $conf/.env ]]
systemctl disable --now ospostgresql
docker compose --env-file "$conf/.env" -f "$app/compose.yaml" --profile '*' down
rm -- "$link" /etc/systemd/system/ospostgresql.service
systemctl daemon-reload
rm -- "$app/bin/ospostgresql" "$app/VERSION" "$app/compose.yaml" "$app/config-location"
rmdir -- "$app/bin" "$app"
echo "Configuration and credentials retained at $conf. Data and backups retained."
