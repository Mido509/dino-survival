#!/bin/sh
# Starts the dedicated server and saves the world before the container stops:
# on SIGTERM (docker stop) it writes "stop" in the command file and waits for the server.
# Extra arguments are passed to the server (e.g. --password=abc --pause-when-empty=false).
DATA="${DATA_DIR:-/data}"
GODOT="${GODOT:-godot}"
GAME="${GAME_DIR:-/game}"
"$GODOT" --headless --path "$GAME" -- --server --data-dir="$DATA" "$@" &
PID=$!
stop() {
	echo stop > "$DATA/server_commands.txt"
	wait "$PID"
}
trap stop TERM INT
wait "$PID"
