#!/usr/bin/env bash
set -Eeuo pipefail

cd "$(dirname "$(readlink -f "$BASH_SOURCE")")"

./extensions.sh
./versions.sh "$@"
./apply-templates.sh "$@"
