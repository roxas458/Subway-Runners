FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive \
    HOME=/home/godot \
    XDG_DATA_HOME=/home/godot/.local/share

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl unzip procps \
    libstdc++6 libgcc-s1 libfontconfig1 libx11-6 libxcursor1 \
    libxinerama1 libxrandr2 libxi6 libasound2 libpulse0 libudev1 \
    libgl1 libwayland-client0 \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://github.com/godotengine/godot-builds/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip -o /tmp/godot.zip \
    && unzip /tmp/godot.zip -d /tmp/godot \
    && install -m 0755 /tmp/godot/Godot_v4.3-stable_linux.x86_64 /usr/local/bin/godot \
    && rm -rf /tmp/godot /tmp/godot.zip

WORKDIR /app
COPY . /app

RUN groupadd --system godot \
    && useradd --system --gid godot --home-dir /home/godot --create-home godot \
    && chown -R godot:godot /app /home/godot

USER godot

ENV PORT=27015 \
    ONLINE_DIRECTORY_URL=https://subway-runners-match-directory.onrender.com

EXPOSE 27015/udp

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD pgrep -f dedicated_server.tscn >/dev/null || exit 1

ENTRYPOINT ["/usr/local/bin/godot", "--headless", "--audio-driver", "Dummy", "--path", "/app", "res://scenes/dedicated_server.tscn", "--"]
CMD ["--port=27015"]
