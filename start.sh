#!/usr/bin/env bash
set -euo pipefail

# ---- настройки ----
: "${SUBNAUTICA_INSTALLATION_PATH:=/subnautica}"
: "${NITROX_WORKDIR:=/opt/nitrox}"
: "${NITROX_SAVE_DIR:=}"
: "${NITROX_SAVES_DIR:=}"
: "${NITROX_VERSION:=1.8.1.0}"
: "${NITROX_DOWNLOAD_URL:=}"
: "${NITROX_FORCE_REINSTALL:=false}"
: "${SERVER_PASSWORD:=}"
: "${SERVER_GAMEMODE:=}"
: "${SERVER_COMMANDS_ENABLED:=}"
: "${SERVER_PVP_ENABLED:=}"
: "${SERVER_KEEP_INVENTORY:=}"
: "${SERVER_WORLD_NAME:=My World}"
: "${SERVER_CFG_PATH:=}"
NITROX_USER="nitrox"
NITROX_UID="10001"

need_root_install_deps() {
  # Если ты добавишь/поменяешь базовый образ и зависимости отвалятся —
  # этот блок подстрахует.
  local missing=0

  command -v unzip >/dev/null 2>&1 || missing=1
  command -v curl  >/dev/null 2>&1 || missing=1

  # libicu — это библиотека, не команда, так что проверим через ldconfig
  if ! ldconfig -p 2>/dev/null | grep -q "libicu"; then
    missing=1
  fi

  return $missing
}

install_deps_if_needed() {
  # Avoid re-installing deps on every start
  if [[ -f /var/lib/nitrox/.deps_installed ]]; then
    return 0
  fi

  if [[ "$(id -u)" -ne 0 ]]; then
    # Не root — поставить пакеты не сможем. Просто выходим, если чего-то не хватает.
    if need_root_install_deps; then
      echo "❌ Не хватает зависимостей, но контейнер запущен не от root."
      echo "Запусти контейнер как root (по умолчанию ENTRYPOINT так и делает) или поставь deps в образ."
      exit 1
    fi
    return 0
  fi

  if need_root_install_deps; then
    echo "📦 Ставлю зависимости (на всякий случай)..."
    apt-get update
    apt-get install -y --no-install-recommends ca-certificates curl unzip libicu70 gosu
    rm -rf /var/lib/apt/lists/*
  fi

  mkdir -p /var/lib/nitrox
  touch /var/lib/nitrox/.deps_installed
}

check_game_path() {
  if [[ ! -d "$SUBNAUTICA_INSTALLATION_PATH" ]]; then
    echo "❌ Папка игры не найдена: $SUBNAUTICA_INSTALLATION_PATH"
    echo "Тебе нужно примонтировать установленную Subnautica в контейнер."
    echo "Например: -v /path/to/Subnautica:$SUBNAUTICA_INSTALLATION_PATH:ro"
    exit 1
  fi

  # Очень грубая проверка, чтобы поймать совсем пустой mount.
  # На Windows/Linux структура отличается, так что не делаем жёсткий чек на конкретный exe.
  if [[ -z "$(ls -A "$SUBNAUTICA_INSTALLATION_PATH" 2>/dev/null || true)" ]]; then
    echo "❌ Папка игры пустая: $SUBNAUTICA_INSTALLATION_PATH"
    exit 1
  fi
}

find_server_entry() {
  # 1) предпочитаем dll (самый типичный вариант)
  local dll
  dll="$(find "$NITROX_WORKDIR" -maxdepth 5 -type f -name "Nitrox.Server*.dll" | head -n 1 || true)"
  if [[ -n "$dll" ]]; then
    echo "$dll"
    return 0
  fi

  # 2) если вдруг есть нативный исполняемый файл (без расширения), берём его
  local bin
  bin="$(find "$NITROX_WORKDIR" -maxdepth 5 -type f -name "Nitrox.Server*" \
        ! -name "*.json" ! -name "*.pdb" ! -name "*.dll" ! -name "*.exe" \
        -perm -111 | head -n 1 || true)"
  if [[ -n "$bin" ]]; then
    echo "$bin"
    return 0
  fi

  # 3) как fallback — exe (обычно под Windows, но пусть будет)
  local exe
  exe="$(find "$NITROX_WORKDIR" -maxdepth 5 -type f -name "Nitrox.Server*.exe" | head -n 1 || true)"
  if [[ -n "$exe" ]]; then
    echo "$exe"
    return 0
  fi

  echo ""
}

current_version() {
  if [[ -f "$NITROX_WORKDIR/.nitrox_version" ]]; then
    cat "$NITROX_WORKDIR/.nitrox_version"
  else
    echo ""
  fi
}

download_nitrox_if_missing() {
  local desired installed asset arch url tmpzip

  desired="${NITROX_VERSION}"
  installed="$(current_version)"

  if [[ -n "$(find_server_entry)" && -z "$installed" && "${NITROX_FORCE_REINSTALL,,}" != "true" ]]; then
    echo "✅ Nitrox уже установлен (версия не записана), пропускаю загрузку"
    echo "$desired" > "$NITROX_WORKDIR/.nitrox_version"
    return 0
  fi

  if [[ -n "$(find_server_entry)" && "$installed" == "$desired" ]]; then
    echo "✅ Nitrox ${installed} уже установлен"
    return 0
  fi

  echo "📦 Устанавливаю Nitrox версии ${desired}..."
  arch="$(uname -m)"
  case "$arch" in
    x86_64) asset="Nitrox_${desired}_linux_x64.zip" ;;
    aarch64|arm64) asset="Nitrox_${desired}_linux_arm64.zip" ;;
    *) echo "Unsupported architecture: $arch" && exit 1 ;;
  esac

  url="${NITROX_DOWNLOAD_URL:-https://github.com/SubnauticaNitrox/Nitrox/releases/download/${desired}/${asset}}"
  mkdir -p "$NITROX_WORKDIR"
  tmpzip="$(mktemp -p /tmp nitrox.XXXX.zip)"
  echo "Downloading $url"
  curl -fL -o "$tmpzip" "$url"
  unzip -qo "$tmpzip" -d "$NITROX_WORKDIR"
  rm -f "$tmpzip"
  echo "$desired" > "$NITROX_WORKDIR/.nitrox_version"
}

setup_save_dir() {
  local target world real_target real_world
  target="${NITROX_SAVE_DIR:-$NITROX_WORKDIR/World}"
  world="$NITROX_WORKDIR/World"
  real_target="$(readlink -f "$target" 2>/dev/null || echo "$target")"
  real_world="$(readlink -f "$world" 2>/dev/null || echo "$world")"

  mkdir -p "$target"

  # Если цель совпадает с World — ничего не делаем
  if [[ "$real_target" == "$real_world" ]]; then
    return 0
  fi

  # Если World уже есть и не ссылка — перенесём содержимое и заменим ссылкой
  if [[ -d "$world" && ! -L "$world" ]]; then
    # перемещаем существующие данные, если целевая пустая
    if [[ -z "$(ls -A "$target" 2>/dev/null)" ]]; then
      cp -a "$world/." "$target/"
    fi
    rm -rf "$world"
  fi
  ln -sfn "$target" "$world"
}

resolve_saves_root() {
  if [[ -n "$NITROX_SAVES_DIR" ]]; then
    echo "$NITROX_SAVES_DIR"
    return
  fi

  if [[ -d "$NITROX_WORKDIR/Nitrox/saves" ]]; then
    echo "$NITROX_WORKDIR/Nitrox/saves"
    return
  fi

  if [[ -d "$NITROX_WORKDIR/saves" ]]; then
    echo "$NITROX_WORKDIR/saves"
    return
  fi

  echo "$NITROX_WORKDIR/Nitrox/saves"
}

set_prop() {
  # usage: set_prop key value file
  local key="$1" value="$2" file="$3"
  [[ -z "$value" ]] && return 0
  touch "$file"
  if grep -q "^${key}=" "$file"; then
    sed -i "s|^${key}=.*|${key}=${value}|" "$file"
  else
    echo "${key}=${value}" >> "$file"
  fi
}

write_config_if_needed() {
  local cfg saves_root gm cmd_disable has_any
  saves_root="$(resolve_saves_root)"
  if [[ -n "$SERVER_CFG_PATH" ]]; then
    cfg="$SERVER_CFG_PATH"
  else
    cfg="$saves_root/$SERVER_WORLD_NAME/server.cfg"
  fi
  gm=""

  has_any="false"
  if env | grep -q '^NITROX_CFG_'; then
    has_any="true"
  fi

  # Only touch file if at least one var is set
  if [[ "$has_any" == "false" && -z "${SERVER_PASSWORD}" && -z "${SERVER_GAMEMODE}" && -z "${SERVER_COMMANDS_ENABLED}" && -z "${SERVER_PVP_ENABLED}" && -z "${SERVER_KEEP_INVENTORY}" ]]; then
    return 0
  fi

  case "${SERVER_GAMEMODE}" in
    1) gm="Survival" ;;
    2) gm="Freedom" ;;
    3) gm="Hardcore" ;;
    4) gm="Creative" ;;
    "") gm="" ;;
    *) gm="${SERVER_GAMEMODE}" ;;
  esac

  if [[ -n "${SERVER_COMMANDS_ENABLED}" ]]; then
    case "${SERVER_COMMANDS_ENABLED,,}" in
      true|1|yes) cmd_disable="False" ;;
      false|0|no) cmd_disable="True" ;;
      *) cmd_disable="${SERVER_COMMANDS_ENABLED}" ;;
    esac
  fi

  mkdir -p "$(dirname "$cfg")"

  set_prop "ServerPassword" "${SERVER_PASSWORD}" "$cfg"
  set_prop "GameMode" "${gm^^}" "$cfg"
  set_prop "DisableConsole" "${cmd_disable:-}" "$cfg"
  set_prop "PvPEnabled" "${SERVER_PVP_ENABLED}" "$cfg"
  set_prop "KeepInventoryOnDeath" "${SERVER_KEEP_INVENTORY}" "$cfg"

  # Apply any NITROX_CFG_* variables as direct key=value pairs
  env | while IFS='=' read -r name value; do
    case "$name" in
      NITROX_CFG_*)
        set_prop "${name#NITROX_CFG_}" "$value" "$cfg"
        ;;
    esac
  done

  echo "📝 Обновлён server.cfg: $cfg"
}

run_server() {
  local entry
  entry="$(find_server_entry)"

  if [[ -z "$entry" ]]; then
    echo "❌ Не нашёл, что запускать (dll/bin/exe) в $NITROX_WORKDIR"
    echo "Содержимое:"
    find "$NITROX_WORKDIR" -maxdepth 3 -type f | sed 's|^| - |'
    exit 1
  fi

    echo "🚀 Запускаю Nitrox Server entry: $entry"
    echo "🎮 SUBNAUTICA_INSTALLATION_PATH=$SUBNAUTICA_INSTALLATION_PATH"
  export SUBNAUTICA_INSTALLATION_PATH

  if [[ "$(id -u)" -eq 0 ]]; then
    chown -R "${NITROX_UID}:${NITROX_UID}" "$NITROX_WORKDIR" || true

    if [[ "$entry" == *.dll ]]; then
      exec gosu "$NITROX_USER" dotnet "$entry"
    else
      exec gosu "$NITROX_USER" "$entry"
    fi
  else
    if [[ "$entry" == *.dll ]]; then
      exec dotnet "$entry"
    else
      exec "$entry"
    fi
  fi
}

install_deps_if_needed
check_game_path
download_nitrox_if_missing
setup_save_dir
write_config_if_needed
run_server
