# TexLite Docker Deployment

[简体中文](README.zh-CN.md) · [Docker Hub](https://hub.docker.com/r/zhongpu/texlite)

Run [TexLite](https://www.npmjs.com/package/texlite) on a host with Docker Engine, the Docker Compose plugin, and standard shell utilities. The image supplies Node.js for TexLite and its initialization helpers. It also includes TeX Live, Git, Harper, and Chromium for server-side draw.io PDF export.

**Upgrading from `scripts/compose.sh`?** The switch to native Compose is a breaking change to the deployment workflow. [Migrate your existing deployment](#migrate-from-deploymentjson) before starting it with the new Compose file.

## Install

Run these commands on the Docker host. They assume a local Docker Engine and the default storage paths.

```sh
git clone https://github.com/SWUFE-DB-Group/TexLite-Docker.git texlite-docker
cd texlite-docker
./scripts/init.sh
docker compose up -d
```

`./scripts/init.sh` only needs to be run once per deployment. It creates missing `.env`, config, and data paths and prompts for an initial administrator password of at least eight characters. If the database already has an active administrator, it exits successfully without prompting or changing the account. Sign in at <http://127.0.0.1:3040> as `admin`, or with the username you configured before initialization.

To customize the deployment, copy `env.example` to `.env` and edit it before running the script. TexLite runs as UID and GID `1000:1000` by default. If your host account uses different IDs, set `TEXLITE_UID` and `TEXLITE_GID` using `id -u` and `id -g` so the container can read and write the mounted directories.

For headless initialization, pass `TEXLITE_INIT_PASSWORD` from your secret store in the environment of `./scripts/init.sh`. The script passes it only to the one-off initialization container. Keep it out of `.env`.

<details>
<summary>Manual initialization with Docker Compose</summary>

Run these commands from the repository directory. If you changed the mount paths in `.env`, create those directories in place of the defaults shown here. The configured UID/GID needs read and write access to both directories.

```sh
test -f .env || cp env.example .env
(umask 077 && mkdir -p \
  "$HOME/.config/texlite-docker" \
  "$HOME/.local/share/texlite-docker")

docker compose config --quiet &&
  docker compose run --rm texlite init &&
  docker compose up -d --wait
```

Enter the initial administrator password when prompted. Each deployment needs to be initialized only once.

</details>

## Configuration

Compose reads `.env` next to `compose.yaml` when run from the checkout. Set host paths as absolute paths, using `${HOME}` for interpolation if desired. The shell environment takes precedence over `.env`. Run `docker compose config` to inspect the resulting configuration.

| Variable | Default | Applies to |
| --- | --- | --- |
| `TEXLITE_UID` / `TEXLITE_GID` | `1000` / `1000` | Numeric user and group for the container and its files. |
| `TEXLITE_CONFIG_DIR` | `${HOME}/.config/texlite-docker` | Host directory mounted at `/config`, containing `texlite.config.json`. |
| `TEXLITE_DATA_DIR` | `${HOME}/.local/share/texlite-docker` | Host directory mounted at `/data`, containing SQLite, projects, PDFs, and history. |
| `TEXLITE_BIND_ADDRESS` | `127.0.0.1` | Host address for the published port. |
| `TEXLITE_HOST_PORT` | `3040` | Published host port. The container listens on `3040`. |
| `TEXLITE_BASE_PATH` | `/` | Public URL path, such as `/texlite` or `/tools/texlite`. |
| `TEXLITE_IMAGE` | `zhongpu/texlite:latest` | Full image reference. Use a versioned tag or digest to pin it. |
| `TEXLITE_INIT_SITE_NAME` | `TexLite` | Site name written to the config on initialization. |
| `TEXLITE_INIT_ADMIN_EMAIL` | Empty | Administrator contact email written to the config on initialization. |
| `TEXLITE_INIT_USERNAME` | `admin` | Initial administrator login. |
| `TEXLITE_INIT_DISPLAY_NAME` | `Administrator` | Initial administrator display name. |

Apply changes to the Compose configuration with `docker compose up -d` so Compose can recreate the container. After initialization, edit the mounted `texlite.config.json` and restart TexLite to change the site name or contact email. Manage administrator accounts in TexLite's User Management page.

## Operations and backups

| Command | Purpose |
| --- | --- |
| `docker compose ps` | Show the service status. |
| `docker compose logs -f texlite` | Follow TexLite logs. |
| `docker compose exec texlite texlite doctor` | Check the running installation. |
| `docker compose run --rm texlite requirements` | Check requirements in a one-off container. |
| `docker compose down` | Remove the service container and its default network. Bind-mounted files remain on the host. |

For an upgrade, stop the service with `docker compose stop texlite` and back up both host directories together. Stopping the service gives SQLite and the project files a consistent backup. Update the checkout with `git pull --ff-only`, update `TEXLITE_IMAGE` if you pin it, and run `docker compose pull` followed by `docker compose up -d`. Check the logs and sign in after updating. Run one TexLite instance per data directory.

## Migrate from deployment.json

<details>
<summary>Show migration steps</summary>

The native workflow uses `.env`. Existing installations continue with their mounted configuration, database, and administrator account.

1. Stop the old service and back up the original config and data directories together. Before updating the checkout, you can stop it with `./scripts/compose.sh stop texlite`. If you already updated, find the old deployment with `docker compose ls -a` or `docker ps` and stop its container.
2. Copy `env.example` to `.env` and transfer the settings below from your old `deployment.json`.

   | Previous key | Variable |
   | --- | --- |
   | `configDir` | `TEXLITE_CONFIG_DIR` |
   | `dataDir` | `TEXLITE_DATA_DIR` |
   | `host` | `TEXLITE_BIND_ADDRESS` |
   | `port` | `TEXLITE_HOST_PORT` |
   | `basePath` | `TEXLITE_BASE_PATH` (defaults to `/` if omitted) |

   Resolve old `~/` paths to the same absolute directories. Set `TEXLITE_UID` and `TEXLITE_GID` to the IDs used by the old container. The old script used the IDs of the account that ran it. If the old container is still present, `docker inspect --format '{{.Config.User}}' OLD_CONTAINER` shows the exact pair.
3. Keep the same Compose project name so Compose can find and replace the existing service. In the same checkout the default name stays the same. If you moved the checkout or used a custom name, set `COMPOSE_PROJECT_NAME` in `.env` to the name shown by `docker compose ls -a`. Check the resolved mounts with `docker compose config` and confirm the config directory contains the old `texlite.config.json`.
4. Run `docker compose up -d` and verify your existing administrator login and projects. An initialized deployment skips the `init` command. Use `TEXLITE_IMAGE` to keep the previous release pinned if you want to migrate Compose and upgrade the image separately.

Update any automation that used the old script. The four first-initialization values in `deployment.json` are already recorded in the existing configuration or database.

</details>

TexLite is designed for small, trusted teams. Treat project sources, project-level `latexmkrc`, Git tokens, and administrator credentials as trusted inputs.

## License

[AGPL-3.0](LICENSE), matching TexLite.
