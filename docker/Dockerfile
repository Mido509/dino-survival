# Dedicated server image. Build from the repository root:
#   docker build -f docker/Dockerfile -t dino-server .
# Runs the project with the official Godot binary (no export needed). Saves, server.cfg and the
# command file live in the /data volume.
FROM debian:bookworm-slim
ARG GODOT_VERSION=4.7.1
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates wget unzip libfontconfig1 \
 && wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" -O /tmp/godot.zip \
 && unzip -q /tmp/godot.zip -d /tmp \
 && mv "/tmp/Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot \
 && rm -rf /tmp/godot.zip /var/lib/apt/lists/* \
 && useradd --create-home --uid 1000 dino \
 && mkdir -p /data && chown dino /data
COPY --chown=dino . /game
USER dino
# imports the assets once at build time, so the server starts right away
RUN godot --headless --path /game --import >/dev/null 2>&1 || true
COPY --chown=dino docker/entrypoint.sh /entrypoint.sh
VOLUME /data
EXPOSE 24680/udp
STOPSIGNAL SIGTERM
ENTRYPOINT ["/bin/sh", "/entrypoint.sh"]
