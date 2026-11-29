#!/usr/bin/env bash
set -euo pipefail
[[ $(bin/ospostgresql version) == "$(cat VERSION)" ]]
bin/ospostgresql help | grep -q 'backup'
bash install.sh --dry-run >/dev/null
for assignment in 'DATA_DIR=/' 'APP_DIR=/opt/../tmp/test' 'ADMIN_PORT=65536' 'PROFILE=custom' 'ADMIN_EMAIL=invalid'; do
 if env "$assignment" bash install.sh --dry-run >/dev/null 2>&1; then
   echo "Unexpected success: $assignment" >&2
   exit 1
 fi
done
