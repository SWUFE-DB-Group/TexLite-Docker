#!/bin/sh
set -eu

cd -- "$(dirname -- "$0")/.."

if [ ! -e .env ]; then
  (umask 077; set -C; cat env.example > .env)
fi

compose_environment="$(docker compose config --environment)"
config_directory=
data_directory=
while IFS= read -r line; do
  case "$line" in
    TEXLITE_CONFIG_DIR=*) config_directory="${line#*=}" ;;
    TEXLITE_DATA_DIR=*) data_directory="${line#*=}" ;;
  esac
done <<EOF
$compose_environment
EOF

(
  umask 077
  mkdir -p -- "${config_directory:-$HOME/.config/texlite-docker}" \
    "${data_directory:-$HOME/.local/share/texlite-docker}"
)

if [ -n "${TEXLITE_INIT_PASSWORD:-}" ]; then
  exec docker compose run --rm -T -e TEXLITE_INIT_PASSWORD texlite init
fi
exec docker compose run --rm texlite init
