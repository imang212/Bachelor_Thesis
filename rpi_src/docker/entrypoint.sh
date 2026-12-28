#!/bin/bash
set -e
source /app/venv/bin/activate
MODEL_PATH="${HAILO_MODEL_PATH:-/app/hailo-rpi5-examples/resources/models/hailo8/yolov8m.hef}"
MODEL_URL="${MODEL_URL:-}" 
if [ ! -f "$MODEL_PATH" ]; then
    if [ -z "$MODEL_URL" ]; then
        echo "[Entrypoint] Chybí model $MODEL_PATH a není nastaveno MODEL_URL." >&2
        exit 1
    fi
    echo "[Entrypoint] Stahuji model do $MODEL_PATH..."
    mkdir -p "$(dirname "$MODEL_PATH")"
    trap 'rm -f "${MODEL_PATH}.tmp"' EXIT
    curl -fL --retry 3 --output "${MODEL_PATH}.tmp" "$MODEL_URL"
    if [ -n "${MODEL_SHA256:-}" ]; then
        echo "${MODEL_SHA256}  ${MODEL_PATH}.tmp" | sha256sum -c -
    fi
    mv "${MODEL_PATH}.tmp" "$MODEL_PATH"
    trap - EXIT
    echo "[Entrypoint] Model stažen."
fi
exec "$@"