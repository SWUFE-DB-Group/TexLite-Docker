#!/bin/bash
set -eu

config_path="${TEXLITE_CONFIG:-/config/texlite.config.json}"

available_engines() {
  engines=""
  for engine in pdflatex xelatex lualatex; do
    if command -v "$engine" >/dev/null 2>&1; then
      engines="${engines}${engines:+,}${engine}"
    fi
  done
  printf '%s' "$engines"
}

require_initial_password() {
  if [ -z "${TEXLITE_INIT_PASSWORD:-}" ]; then
    echo "TexLite initialization requires an administrator password. Run 'docker compose run --rm texlite init' from a terminal, or pass TEXLITE_INIT_PASSWORD to the one-off init container." >&2
    exit 1
  fi
  if [ "${#TEXLITE_INIT_PASSWORD}" -lt 8 ]; then
    echo "TEXLITE_INIT_PASSWORD must contain at least 8 characters." >&2
    exit 1
  fi
}

create_initial_config() {
  engines="$(available_engines)"
  if [ -z "$engines" ]; then
    echo "No supported LaTeX engine was found in the selected TeX Live image." >&2
    exit 1
  fi

  export TEXLITE_DOCKER_ENGINES="$engines"
  node /usr/local/lib/texlite-docker/create-config.mjs "$config_path"
}

initialize() (
  config_directory="$(dirname -- "$config_path")"
  mkdir -p -m 0700 -- "$config_directory"
  exec 9<"$config_directory"
  flock 9

  if [ -f "$config_path" ]; then
    initialized="$(node /usr/local/lib/texlite-docker/check-initialized.mjs "$config_path")"
    if [ "$initialized" = "true" ]; then
      echo "TexLite is already initialized."
      exit 0
    fi
  fi

  if [ "$1" = "init" ] && [ -z "${TEXLITE_INIT_PASSWORD:-}" ] && [ -t 0 ]; then
    IFS= read -r -s -p "Initial administrator password (at least 8 characters): " TEXLITE_INIT_PASSWORD
    printf '\n' >&2
    export TEXLITE_INIT_PASSWORD
  fi
  require_initial_password

  if [ -f "$config_path" ]; then
    exec texlite init
  fi

  create_initial_config
  if ! texlite init; then
    rm -f "$config_path"
    echo "Initialization failed; the generated configuration was removed so you can correct the problem and retry." >&2
    exit 1
  fi
)

command="${1:-serve}"
case "$command" in
  serve)
    if [ ! -f "$config_path" ]; then
      initialize serve
      echo "TexLite initialized." >&2
    fi
    unset TEXLITE_INIT_PASSWORD
    exec texlite serve
    ;;
  init)
    initialize init
    ;;
  *)
    exec texlite "$@"
    ;;
esac
