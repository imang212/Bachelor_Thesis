#!/usr/bin/env bash
set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT_DIR" || exit 1

ENV_FILE="${ENV_FILE:-.env}"
MODE="all"
WITH_RTSP=0
CHECK_SYSTEMD=1

for arg in "$@"; do
  case "$arg" in
    --backend)     MODE="backend" ;;      # jen postgres, api, dashboard
    --no-pipeline) MODE="no-pipeline" ;;  # vse krome ai_pipeline / RTSP
    --no-systemd)  CHECK_SYSTEMD=0 ;;     # napr. na PC mimo RPi
    --with-rtsp)   WITH_RTSP=1 ;;
    -h|--help)
      echo "Pouziti: $0 [--backend|--no-pipeline] [--no-systemd] [--with-rtsp]"
      exit 0
      ;;
    *)
      echo "Neznamy parametr: $arg" >&2
      echo "Pouziti: $0 [--backend|--no-pipeline] [--no-systemd] [--with-rtsp]" >&2
      exit 2
      ;;
  esac
done

PASS=0
FAIL=0
WARN=0

ok()   { printf "[PASS] %s\n" "$1"; PASS=$((PASS + 1)); }
fail() { printf "[FAIL] %s\n" "$1"; FAIL=$((FAIL + 1)); }
warn() { printf "[WARN] %s\n" "$1"; WARN=$((WARN + 1)); }

get_env() {
  local key="$1" default="${2:-}"
  local val=""
  if [[ -f "$ENV_FILE" ]]; then
    val="$(grep -E "^${key}=" "$ENV_FILE" 2>/dev/null | head -n1 | cut -d'=' -f2- | tr -d '\r' | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//" || true)"
  fi
  printf '%s' "${val:-$default}"
}

tcp_open() {
  python3 - "$1" "$2" <<'PY' >/dev/null 2>&1
import socket, sys
with socket.create_connection((sys.argv[1], int(sys.argv[2])), timeout=3):
    pass
PY
}

container_status() {
  docker inspect -f '{{.State.Status}}' "$1" 2>/dev/null || echo "missing"
}

container_health() {
  docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$1" 2>/dev/null || echo "missing"
}

POSTGRES_PORT="$(get_env POSTGRES_PORT 5433)"
MQTT_PORT="$(get_env MQTT_PORT 1883)"
MQTT_HOST="$(get_env MQTT_HOST "$(get_env MQTT_BROKER 127.0.0.1)")"
if [[ "$MQTT_HOST" == "mqtt" || "$MQTT_HOST" == "localhost" ]]; then
  MQTT_CHECK_HOST="127.0.0.1"
else
  MQTT_CHECK_HOST="$MQTT_HOST"
fi

if [[ "$CHECK_SYSTEMD" -eq 1 ]]; then
  echo "=== 1. Konfliktni nativni systemd sluzby ==="
  for svc in database_mqtt.service detection_pipeline.service api.service; do
    state="$(systemctl is-active "$svc" 2>/dev/null || true)"
    if [[ "$state" == "active" ]]; then
      fail "Nativni sluzba $svc stale bezi (muze kolidovat s Dockerem)"
    else
      ok "Nativni sluzba $svc neni aktivni (${state:-unknown})"
    fi
  done
  echo
fi

echo "=== 2. Stav Docker kontejneru (rezim: $MODE) ==="
case "$MODE" in
  backend)     CONTAINERS=(hailo_db hailo_api hailo_dashboard) ;;
  no-pipeline) CONTAINERS=(hailo_db hailo_mqtt hailo_db_subscriber hailo_api hailo_dashboard) ;;
  *)           CONTAINERS=(hailo_db hailo_mqtt hailo_db_subscriber hailo_api hailo_dashboard detection_pipeline) ;;
esac

for c in "${CONTAINERS[@]}"; do
  st="$(container_status "$c")"
  hl="$(container_health "$c")"
  if [[ "$st" == "running" ]]; then
    if [[ "$hl" == "unhealthy" || "$hl" == "starting" ]]; then
      fail "$c bezi, ale healthcheck je '$hl'"
    else
      ok "$c bezi (health: $hl)"
    fi
  elif [[ "$c" == "hailo_mqtt" && "$st" == "missing" ]]; then
    warn "hailo_mqtt neexistuje (pokud nepouzivas externi broker, zapni --profile bundled-mqtt)"
  elif [[ "$c" == "detection_pipeline" && "$st" == "exited" ]]; then
    code="$(docker inspect -f '{{.State.ExitCode}}' "$c" 2>/dev/null || echo "?")"
    warn "detection_pipeline je exited (ExitCode=$code) - pravdepodobne dohralo sample_video.mp4 (EOS)"
  else
    fail "$c ma stav '$st'"
  fi
done

echo
echo "=== 3. PostgreSQL (hailo_db) ==="
if [[ "$(container_status hailo_db)" == "running" ]]; then
  pg_port="$(docker exec hailo_db sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -h 127.0.0.1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc "SHOW port;"' 2>/dev/null | tr -d '[:space:]' || true)"
  if [[ -n "$pg_port" ]]; then
    ok "PostgreSQL uvnitr hailo_db odpovida na portu $pg_port"
  else
    fail "Dotaz uvnitr hailo_db selhal (zkontroluj prihlasovaci udaje nebo init skripty)"
  fi

  if tcp_open 127.0.0.1 "$POSTGRES_PORT"; then
    ok "Hostitelsky port PostgreSQL 127.0.0.1:$POSTGRES_PORT je otevreny"
  else
    fail "127.0.0.1:$POSTGRES_PORT neodpovida (over mapovani :5432 vs :5433 v docker-compose.yml)"
  fi

  tables="$(docker exec hailo_db sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -h 127.0.0.1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc "SELECT count(*) FROM information_schema.tables WHERE table_schema='\''public'\'';"' 2>/dev/null | tr -d '[:space:]' || true)"
  if [[ "$tables" =~ ^[0-9]+$ && "$tables" -gt 0 ]]; then
    ok "Ve schematu 'public' je tabulek: $tables"
  else
    fail "Ve schematu 'public' nejsou tabulky nebo selhal SQL dotaz"
  fi
else
  fail "Preskoceno - hailo_db nebezi"
fi

if [[ "$MODE" != "backend" ]]; then
  echo
  echo "=== 4. MQTT broker ==="
  if tcp_open "$MQTT_CHECK_HOST" "$MQTT_PORT"; then
    ok "MQTT broker na $MQTT_CHECK_HOST:$MQTT_PORT je dostupny"
  else
    fail "Na $MQTT_CHECK_HOST:$MQTT_PORT nic neposloucha"
  fi

  echo
  echo "=== 5. DB Subscriber (hailo_db_subscriber) ==="
  if [[ "$(container_status hailo_db_subscriber)" == "running" ]]; then
    sub_errs="$(docker logs --tail 50 hailo_db_subscriber 2>&1 | grep -iE "Traceback|Connection refused|timed out|OperationalError|Authentication failed|not authorised" | tail -n 3 || true)"
    if [[ -n "$sub_errs" ]]; then
      fail "Chyby v logu hailo_db_subscriber:"
      printf '%s\n' "$sub_errs" | sed 's/^/       /'
    else
      ok "Log hailo_db_subscriber (poslednich 50 radku) bez zjevnych chyb"
    fi
  else
    fail "Preskoceno - hailo_db_subscriber nebezi"
  fi
fi

echo
echo "=== 6. FastAPI (hailo_api) ==="
api_code="$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:8000/openapi.json || echo 000)"
if [[ "$api_code" == "200" ]]; then
  ok "API /openapi.json vraci HTTP 200"
else
  fail "API /openapi.json vratilo HTTP $api_code"
fi
db_status_code="$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:8000/database/status || echo 000)"
if [[ "$db_status_code" == "200" ]]; then
  ok "API /database/status vraci HTTP 200"
else
  warn "API /database/status vratilo HTTP $db_status_code (over cestu endpointu nebo DB_PORT)"
fi

echo
echo "=== 7. Streamlit Dashboard (hailo_dashboard) ==="
dash_code="$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:8501/_stcore/health || echo 000)"
if [[ "$dash_code" == "200" ]]; then
  ok "Dashboard /_stcore/health vraci HTTP 200"
else
  fail "Dashboard /_stcore/health vratilo HTTP $dash_code"
fi
if [[ "$(container_status hailo_dashboard)" == "running" ]]; then
  if docker exec hailo_dashboard python3.11 -c "import urllib.request; urllib.request.urlopen('http://api:8000/openapi.json', timeout=5)" >/dev/null 2>&1; then
    ok "hailo_dashboard se dovola na interni API (http://api:8000)"
  else
    fail "hailo_dashboard se nedokaze pripojit na http://api:8000"
  fi
fi

if [[ "$MODE" == "all" ]]; then
  echo
  echo "=== 8. AI Pipeline a RTSP ==="
  if [[ "$(container_status detection_pipeline)" == "running" ]]; then
    pipe_errs="$(docker logs --tail 60 detection_pipeline 2>&1 | grep -iE "Connection error: timed out|Traceback|std::invalid_argument|HAILO_UNSUPPORTED_FW_VERSION" | tail -n 3 || true)"
    if [[ -n "$pipe_errs" ]]; then
      warn "Varovani/chyby v logu detection_pipeline:"
      printf '%s\n' "$pipe_errs" | sed 's/^/       /'
    else
      ok "Log detection_pipeline bez kritickych chyb"
    fi

    if tcp_open 127.0.0.1 8554; then
      ok "RTSP port 127.0.0.1:8554 je otevreny"
      if [[ "$WITH_RTSP" -eq 1 ]]; then
        if timeout 15 ffprobe -v error -rtsp_transport tcp -analyzeduration 15000000 -probesize 15000000 -show_entries stream=codec_name,width,height -of csv=p=0 rtsp://127.0.0.1:8554/hailo_stream 2>/dev/null | grep -q "h264"; then
          ok "ffprobe precetl H.264 stream na /hailo_stream"
        else
          fail "ffprobe nedokazal precist /hailo_stream"
        fi
      else
        warn "Aktivni test ffprobe preskocen (spust s --with-rtsp, kdyz zrovna nesledujes stream)"
      fi
    else
      fail "RTSP port 127.0.0.1:8554 neni otevreny"
    fi
  else
    warn "Preskoceny testy RTSP - detection_pipeline zrovna nebezi"
  fi
fi

echo
echo "=== SOUHRN: PASS=$PASS | WARN=$WARN | FAIL=$FAIL ==="
[[ "$FAIL" -eq 0 ]]