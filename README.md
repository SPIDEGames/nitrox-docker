# Nitrox Dedicated Server
**Ubuntu 22.04 · .NET 9**

Multiplayer **Nitrox** server for **Subnautica** with persistent storage and full
server configuration via environment variables.

---

## Quick Start

```bash
docker run -d --name nitrox \
  -p 11000:11000/udp -p 11000:11000/tcp \
  -e SUBNAUTICA_INSTALLATION_PATH=/subnautica \
  -e NITROX_WORKDIR=/opt/nitrox \
  -e NITROX_SAVES_DIR=/opt/nitrox/Nitrox/saves \
  -e SERVER_WORLD_NAME="My World" \
  -v /path/to/Subnautica:/subnautica:ro \
  -v nitrox_data:/opt/nitrox \
  -v /path/to/local/Saves:/opt/nitrox/Nitrox/saves \
  spidegames/nitrox_server:latest
```

---

## Ports

- `11000/udp`, `11000/tcp` — default Nitrox server ports.

---

## Volumes

- `NITROX_WORKDIR` (default `/opt/nitrox`)
  Stores Nitrox binaries and runtime files. Mount a volume here to avoid
  re-downloading on every start.

- `NITROX_SAVES_DIR`
  Root directory for `Nitrox/saves/<World>` folders.
  **For current Nitrox builds, the actual saves path is `/opt/nitrox/Nitrox/saves`.**
  Mount a local folder directly to this path if you want to manage saves on the host.

Example (docker-compose):
```yaml
volumes:
  nitrox_data:
```

---

## Environment Variables

*(All optional unless marked required)*

### Required
- `SUBNAUTICA_INSTALLATION_PATH` — path to the mounted Subnautica installation.

### Core
- `NITROX_WORKDIR` (default `/opt/nitrox`) — Nitrox working directory.
- `NITROX_VERSION` (default `1.8.1.0`) — Nitrox version to install.
- `NITROX_DOWNLOAD_URL` — custom zip URL (overrides version-based download).
- `NITROX_FORCE_REINSTALL` (default `false`) — force re-download even if installed.

### Saves / Worlds
- `NITROX_SAVES_DIR` — root for saves (recommended: `/opt/nitrox/Nitrox/saves`).
- `SERVER_WORLD_NAME` (default `My World`) — world folder name under saves.
- `SERVER_CFG_PATH` — explicit path to `server.cfg` (overrides `NITROX_SAVES_DIR` + `SERVER_WORLD_NAME`).

### Server config (server.cfg)

These map to common settings in `server.cfg`:
- `SERVER_PASSWORD`
- `SERVER_GAMEMODE` — `1`=Survival, `2`=Freedom, `3`=Hardcore, `4`=Creative (or custom string)
- `SERVER_COMMANDS_ENABLED` — `true/false` (mapped to `DisableConsole`)
- `SERVER_PVP_ENABLED` — `true/false`
- `SERVER_KEEP_INVENTORY` — `true/false` (mapped to `KeepInventoryOnDeath`)

#### Full config passthrough
Any variable with prefix `NITROX_CFG_` is written directly to `server.cfg` as
`Key=Value`:
```yaml
environment:
  NITROX_CFG_SaveInterval: "60000"
  NITROX_CFG_MaxConnections: "50"
  NITROX_CFG_AutoPortForward: "False"
```

---

## Behavior

- On first start, downloads `Nitrox_${NITROX_VERSION}_linux_<arch>.zip` into `NITROX_WORKDIR`.
- Caches installed version in `.nitrox_version`.
- Dependency install is performed once (marker: `/var/lib/nitrox/.deps_installed`).
- Entry point is stored outside the workdir so a mounted volume won’t overwrite it.
- Runs as user `nitrox` (UID `10001`), switches via `gosu` when started as root.
- `server.cfg` is written into the world folder under saves.

---

## docker-compose Example

```yaml
services:
  nitrox:
    image: spidegames/nitrox_server:latest
    environment:
      SUBNAUTICA_INSTALLATION_PATH: /subnautica
      NITROX_WORKDIR: /opt/nitrox
      NITROX_SAVES_DIR: /opt/nitrox/Nitrox/saves
      SERVER_WORLD_NAME: "My World"
      SERVER_PASSWORD: "secret"
      SERVER_GAMEMODE: "1"
      # SERVER_COMMANDS_ENABLED: "false"
      # SERVER_PVP_ENABLED: "false"
      # SERVER_KEEP_INVENTORY: "true"
      # SERVER_CFG_PATH: /opt/nitrox/Nitrox/saves/My World/server.cfg
      # NITROX_CFG_SaveInterval: "60000"
    volumes:
      - /path/to/Subnautica:/subnautica:ro
      - nitrox_data:/opt/nitrox
      - /path/to/local/Saves:/opt/nitrox/Nitrox/saves
    ports:
      - "11000:11000/udp"
      - "11000:11000/tcp"
    restart: unless-stopped

volumes:
  nitrox_data:
```

---

## Tips

- **Upgrade / downgrade:** rebuild with `--build-arg NITROX_VERSION=...`, then restart.
- **Force re-download:** set `NITROX_FORCE_REINSTALL=true` or remove the `nitrox_data` volume.
- **Reset saves:** delete the host save folder (bind-mount) or remove the project volumes (`docker compose down -v`).

---

# Nitrox Dedicated Server (Русская версия)
**Ubuntu 22.04 · .NET 9**

Многопользовательский **Nitrox** сервер для **Subnautica** с постоянным хранением
и полной настройкой через переменные окружения.

---

## Быстрый старт

```bash
docker run -d --name nitrox \
  -p 11000:11000/udp -p 11000:11000/tcp \
  -e SUBNAUTICA_INSTALLATION_PATH=/subnautica \
  -e NITROX_WORKDIR=/opt/nitrox \
  -e NITROX_SAVES_DIR=/opt/nitrox/Nitrox/saves \
  -e SERVER_WORLD_NAME="My World" \
  -v /path/to/Subnautica:/subnautica:ro \
  -v nitrox_data:/opt/nitrox \
  -v /path/to/local/Saves:/opt/nitrox/Nitrox/saves \
  spidegames/nitrox_server:latest
```

---

## Порты

- `11000/udp`, `11000/tcp` — стандартные порты Nitrox.

---

## Тома

- `NITROX_WORKDIR` (по умолчанию `/opt/nitrox`)
  Хранит бинарники и runtime файлы Nitrox. Рекомендуется монтировать volume,
  чтобы не скачивать Nitroх при каждом старте.

- `NITROX_SAVES_DIR`
  Корень сохранений `Nitrox/saves/<World>`.
  **В текущих сборках Nitrox путь сохранений — `/opt/nitrox/Nitrox/saves`.**
  Если хотите управлять сейвами на хосте, монтируйте папку прямо сюда.

Пример (docker-compose):
```yaml
volumes:
  nitrox_data:
```

---

## Переменные окружения

*(Все опциональны, если не указано иначе)*

### Обязательные
- `SUBNAUTICA_INSTALLATION_PATH` — путь к смонтированной папке Subnautica.

### Основные
- `NITROX_WORKDIR` (по умолчанию `/opt/nitrox`) — рабочая директория Nitrox.
- `NITROX_VERSION` (по умолчанию `1.8.1.0`) — версия Nitrox.
- `NITROX_DOWNLOAD_URL` — кастомный URL архива (перебивает версию).
- `NITROX_FORCE_REINSTALL` (по умолчанию `false`) — принудительная переустановка.

### Сейвы / миры
- `NITROX_SAVES_DIR` — корень сохранений (рекомендуется `/opt/nitrox/Nitrox/saves`).
- `SERVER_WORLD_NAME` (по умолчанию `My World`) — название папки мира.
- `SERVER_CFG_PATH` — явный путь до `server.cfg` (перебивает `NITROX_SAVES_DIR` + `SERVER_WORLD_NAME`).

### Настройки сервера (server.cfg)

Упрощённые алиасы:
- `SERVER_PASSWORD`
- `SERVER_GAMEMODE` — `1`=Survival, `2`=Freedom, `3`=Hardcore, `4`=Creative (или строка)
- `SERVER_COMMANDS_ENABLED` — `true/false` (маппится на `DisableConsole`)
- `SERVER_PVP_ENABLED` — `true/false`
- `SERVER_KEEP_INVENTORY` — `true/false` (маппится на `KeepInventoryOnDeath`)

#### Полная передача конфига
Любая переменная с префиксом `NITROX_CFG_` записывается в `server.cfg` как `Key=Value`:
```yaml
environment:
  NITROX_CFG_SaveInterval: "60000"
  NITROX_CFG_MaxConnections: "50"
  NITROX_CFG_AutoPortForward: "False"
```

---

## Поведение

- При первом старте скачивает `Nitrox_${NITROX_VERSION}_linux_<arch>.zip` в `NITROX_WORKDIR`.
- Кэширует установленную версию в `.nitrox_version`.
- Зависимости ставятся один раз (маркер: `/var/lib/nitrox/.deps_installed`).
- Entry point хранится вне рабочей директории, чтобы volume его не затирал.
- Запускается под пользователем `nitrox` (UID `10001`), при старте от root — через `gosu`.
- `server.cfg` пишется в папку мира внутри сохранений.

---

## Пример docker-compose

```yaml
services:
  nitrox:
    image: spidegames/nitrox_server:latest
    environment:
      SUBNAUTICA_INSTALLATION_PATH: /subnautica
      NITROX_WORKDIR: /opt/nitrox
      NITROX_SAVES_DIR: /opt/nitrox/Nitrox/saves
      SERVER_WORLD_NAME: "My World"
      SERVER_PASSWORD: "secret"
      SERVER_GAMEMODE: "1"
      # SERVER_COMMANDS_ENABLED: "false"
      # SERVER_PVP_ENABLED: "false"
      # SERVER_KEEP_INVENTORY: "true"
      # SERVER_CFG_PATH: /opt/nitrox/Nitrox/saves/My World/server.cfg
      # NITROX_CFG_SaveInterval: "60000"
    volumes:
      - /path/to/Subnautica:/subnautica:ro
      - nitrox_data:/opt/nitrox
      - /path/to/local/Saves:/opt/nitrox/Nitrox/saves
    ports:
      - "11000:11000/udp"
      - "11000:11000/tcp"
    restart: unless-stopped

volumes:
  nitrox_data:
```

---

## Подсказки

- **Обновить/откатить версию:** пересоберите образ с `--build-arg NITROX_VERSION=...` и перезапустите.
- **Принудительная переустановка:** `NITROX_FORCE_REINSTALL=true` или удалите volume `nitrox_data`.
- **Сбросить сейвы:** удалите папку сейвов на хосте (bind-mount) или удалите тома проекта (`docker compose down -v`).