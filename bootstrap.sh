#!/usr/bin/env bash
set -euo pipefail
version=${VERSION:-v0.1.0}
[[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
dir=$(mktemp -d)
trap 'rm -rf -- "$dir"' EXIT
git clone -q --depth 1 --branch "$version" https://github.com/ogsvnv/ospostgresql.git "$dir/src"
sudo bash "$dir/src/install.sh" "$@"
