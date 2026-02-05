FROM ubuntu:22.04

ARG DEBIAN_FRONTEND=noninteractive

# Базовые зависимости + gosu (чтобы красиво дропать права)
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl unzip \
    libicu70 \
    gosu \
    wget \
 && rm -rf /var/lib/apt/lists/*

# .NET runtime 9 (требуется серверу Nitrox)
RUN set -e; \
    wget https://packages.microsoft.com/config/ubuntu/22.04/packages-microsoft-prod.deb -O /tmp/packages-microsoft-prod.deb; \
    dpkg -i /tmp/packages-microsoft-prod.deb; \
    rm /tmp/packages-microsoft-prod.deb; \
    apt-get update; \
    apt-get install -y --no-install-recommends dotnet-runtime-9.0; \
    rm -rf /var/lib/apt/lists/*

WORKDIR /opt/nitrox

# Версия Nitrox и опциональный URL (на runtime скачивается, если /opt/nitrox пуст)
ARG NITROX_VERSION=1.8.1.0
ENV NITROX_VERSION=${NITROX_VERSION}
ENV NITROX_DOWNLOAD_URL=

# Юзер без root
RUN useradd -m -u 10001 nitrox

# Переменная пути к игре (Nitrox её требует)
ENV SUBNAUTICA_INSTALLATION_PATH=/subnautica

# Порты (могут отличаться по версии — но как базово ок)
EXPOSE 11000/udp 11000/tcp

# Кладём entrypoint вне /opt/nitrox, чтобы том его не перекрывал
RUN mkdir -p /opt/nitrox-entry
COPY start.sh /opt/nitrox-entry/start.sh
RUN chmod +x /opt/nitrox-entry/start.sh

ENV NITROX_WORKDIR=/opt/nitrox
ENV NITROX_SAVE_DIR=

ENTRYPOINT ["/opt/nitrox-entry/start.sh"]
