# TexLite Docker 部署

[English](README.md) · [Docker Hub](https://hub.docker.com/r/zhongpu/texlite)

宿主机只需 Docker Engine、Docker Compose 插件和系统自带的 Shell 工具即可部署 [TexLite](https://www.npmjs.com/package/texlite)。镜像提供 TexLite 和初始化辅助程序所需的 Node.js，并内置 TeX Live、Git、Harper 和 Chromium，可在服务端将 draw.io 图表导出为 PDF。

**正从 `scripts/compose.sh` 升级？** 切换到原生 Compose 是部署流程的破坏性变更。使用新版 Compose 配置前，请先[迁移现有部署](#从-deploymentjson-迁移)。

## 首次部署

在 Docker 宿主机执行以下命令。示例使用本机 Docker Engine 和默认存储路径。

```sh
git clone https://github.com/SWUFE-DB-Group/TexLite-Docker.git texlite-docker
cd texlite-docker
./scripts/init.sh
docker compose up -d
```

`./scripts/init.sh` 对每套部署只需执行一次。它会创建缺失的 `.env`、配置目录和数据目录，并提示输入至少八个字符的初始管理员密码。若数据库已有启用的管理员，脚本会直接成功退出。服务启动后，访问 <http://127.0.0.1:3040>，用 `admin` 或初始化前配置的用户名登录。

如需自定义部署，先将 `env.example` 复制为 `.env` 并编辑，再执行脚本。TexLite 默认以 UID/GID `1000:1000` 运行。如果宿主机账户的 ID 不同，可根据 `id -u` 和 `id -g` 的输出设置 `TEXLITE_UID` 和 `TEXLITE_GID`，让容器能读写挂载目录。

无人值守初始化时，从凭据存储将 `TEXLITE_INIT_PASSWORD` 提供给 `./scripts/init.sh` 进程。脚本只把密码传给一次性初始化容器，请勿写入 `.env`。

<details>
<summary>手动初始化（原生 Compose）</summary>

在仓库目录执行以下命令。如果在 `.env` 中自定义了挂载路径，请按实际路径创建目录，并确保配置的 UID/GID 能读写两个目录。

```sh
test -f .env || cp env.example .env
(umask 077 && mkdir -p \
  "$HOME/.config/texlite-docker" \
  "$HOME/.local/share/texlite-docker")

docker compose config --quiet &&
  docker compose run --rm texlite init &&
  docker compose up -d --wait
```

按提示输入初始管理员密码。每套部署只需初始化一次。

</details>

## 配置参考

在仓库目录运行 Compose 时，它会读取 `compose.yaml` 旁边的 `.env`。宿主机路径使用绝对路径，也可以用 `${HOME}` 插值。Shell 环境变量优先于 `.env`。执行 `docker compose config` 可以查看最终配置。

| 变量 | 默认值 | 用途 |
| --- | --- | --- |
| `TEXLITE_UID` / `TEXLITE_GID` | `1000` / `1000` | 容器进程和所创建文件的数字用户 ID 与组 ID。 |
| `TEXLITE_CONFIG_DIR` | `${HOME}/.config/texlite-docker` | 挂载到 `/config`，存放 `texlite.config.json`。 |
| `TEXLITE_DATA_DIR` | `${HOME}/.local/share/texlite-docker` | 挂载到 `/data`，存放 SQLite、项目、PDF 和历史版本。 |
| `TEXLITE_BIND_ADDRESS` | `127.0.0.1` | 发布端口的宿主机绑定地址。 |
| `TEXLITE_HOST_PORT` | `3040` | 发布的宿主机端口。容器监听 `3040`。 |
| `TEXLITE_BASE_PATH` | `/` | 对外访问的 URL 前缀，例如 `/texlite` 或 `/tools/texlite`。 |
| `TEXLITE_IMAGE` | `zhongpu/texlite:latest` | 完整镜像引用。可用版本标签或摘要固定镜像。 |
| `TEXLITE_INIT_SITE_NAME` | `TexLite` | 首次初始化时写入配置的站点名称。 |
| `TEXLITE_INIT_ADMIN_EMAIL` | 留空 | 首次初始化时写入配置的管理员联系邮箱。 |
| `TEXLITE_INIT_USERNAME` | `admin` | 初始管理员的登录名。 |
| `TEXLITE_INIT_DISPLAY_NAME` | `Administrator` | 初始管理员的显示名称。 |

修改 Compose 配置后，执行 `docker compose up -d` 以按需重建容器。初始化后，修改已挂载的 `texlite.config.json` 并重启服务可更新站点名称或联系邮箱。管理员账号在 TexLite 的「用户管理」页面管理。

## 运维与备份

| 命令 | 用途 |
| --- | --- |
| `docker compose ps` | 查看服务状态。 |
| `docker compose logs -f texlite` | 持续查看 TexLite 日志。 |
| `docker compose exec texlite texlite doctor` | 检查正在运行的安装。 |
| `docker compose run --rm texlite requirements` | 在一次性容器中检查运行依赖。 |
| `docker compose down` | 移除容器和默认网络。绑定挂载的数据仍保存在宿主机。 |

升级时，先用 `docker compose stop texlite` 停止服务，再一起备份两个宿主机目录，保证 SQLite 和项目文件一致。运行 `git pull --ff-only` 更新仓库。如果固定了镜像版本，请更新 `TEXLITE_IMAGE`。执行 `docker compose pull` 和 `docker compose up -d`，然后检查日志并登录确认。每个数据目录只供一个 TexLite 实例使用。

## 从 deployment.json 迁移

<details>
<summary>展开迁移步骤</summary>

原生 Compose 使用 `.env`。已部署的实例继续使用原有的配置、数据库和管理员账号。

1. 停止旧服务，一起备份原配置目录和数据目录。更新仓库前可执行 `./scripts/compose.sh stop texlite`。如果已经更新，用 `docker compose ls -a` 或 `docker ps` 找到旧部署并停止其容器。
2. 将 `env.example` 复制为 `.env`，把旧 `deployment.json` 中的设置迁过来。

   | 旧配置项 | 变量 |
   | --- | --- |
   | `configDir` | `TEXLITE_CONFIG_DIR` |
   | `dataDir` | `TEXLITE_DATA_DIR` |
   | `host` | `TEXLITE_BIND_ADDRESS` |
   | `port` | `TEXLITE_HOST_PORT` |
   | `basePath` | `TEXLITE_BASE_PATH`（原配置省略时默认为 `/`） |

   将以 `~/` 开头的旧路径展开为指向同一目录的绝对路径。`TEXLITE_UID` 和 `TEXLITE_GID` 沿用旧容器的 ID。旧脚本使用运行它的账户 ID。如果旧容器还在，可以用 `docker inspect --format '{{.Config.User}}' OLD_CONTAINER` 查看准确值。
3. 沿用原 Compose 项目名，便于 Compose 找到并替换原服务。同一个仓库目录的默认项目名保持一致。如果迁移了仓库目录或曾自定义项目名，在 `.env` 中将 `COMPOSE_PROJECT_NAME` 设为 `docker compose ls -a` 显示的旧名称。运行 `docker compose config` 确认挂载路径，并确认配置目录仍包含原来的 `texlite.config.json`。
4. 执行 `docker compose up -d`，验证原管理员能登录、原项目可以访问。已初始化的实例跳过 `init`。如需分开进行 Compose 迁移和镜像升级，可以用 `TEXLITE_IMAGE` 固定原镜像版本。

将调用旧脚本的自动化任务改为直接调用 Compose。旧配置中的四个初始化值已写入现有配置或数据库。

</details>

TexLite 面向小型可信团队。请将项目源码、项目级 `latexmkrc`、Git token 和管理员凭据视为可信输入。

## 许可证

本部署仓库采用与 TexLite 一致的 [AGPL-3.0](LICENSE) 许可证。
