# 本地一键部署

完整说明见仓库根目录 [README.md](../../README.md) 的 Local one-click deploy，以及中文版 [docs/zh-CN/README.md](../../docs/zh-CN/README.md) 的本地一键部署。

在 Dify 仓库根目录执行。运行数据挂载到 `~/documents/container/server/dify`。

## 前置条件

- Docker 与 Docker Compose v2.35.0 及以上
- 本机 `80`、`443` 端口空闲

## 一键命令

| 操作 | 命令 | 作用 |
| --- | --- | --- |
| 一键部署 | `bash up.sh` | 同步运行文件、构建本地镜像、启动整套服务 |
| 一键停止 | `bash down.sh` | 停止并移除容器，保留挂载数据 |
| 一键启动 | `bash start.sh` | 使用已有镜像启动，不重新构建 |

首次部署或代码变更后用 `bash up.sh`。停止后再开用 `bash start.sh`。

## 辅助命令

| 命令 | 作用 |
| --- | --- |
| `bash sync.sh` | 只同步 `~/documents/container/server/dify` 和 `docker/.env` |
| `bash build.sh` | 只构建本地镜像，并拉取 plugin_daemon、sandbox 官方镜像 |

## 访问

浏览器打开 `http://127.0.0.1/install` 完成管理员初始化。

## 数据位置

- 应用存储：`~/documents/container/server/dify/volumes/app/storage`
- PostgreSQL：`~/documents/container/server/dify/volumes/db/data`
- Redis：`~/documents/container/server/dify/volumes/redis/data`
- Weaviate：`~/documents/container/server/dify/volumes/weaviate`
- 插件与沙箱：`~/documents/container/server/dify/volumes/plugin_daemon`、`sandbox`、`local_sandbox`

`bash down.sh` 不会删除上述目录。
