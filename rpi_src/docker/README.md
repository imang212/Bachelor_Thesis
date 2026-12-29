# Docker deployment
Runs the traffic-detection system as a set of Docker containers: PostgreSQL, optional bundled Mosquitto MQTT broker, optional simulated IP camera (`videos/sample_video.mp4`), the Hailo-8 detection pipeline, an MQTT-to-PostgreSQL subscriber, the FastAPI backend, and the Streamlit dashboard.

All commands below are run from the **repository root**, because that is where the `.env` file, `models/`, and `videos/` folders live. Paths inside `rpi_src/docker/docker-compose.yml` are relative to `rpi_src/docker/`, so the repository root is referenced via `../..`.

## Architecture
Default **Hailo edge mode (`--profile hailo`)** processes `videos/sample_video.mp4` directly inside `ai_pipeline`, serves the annotated H.264 stream on port `8554` (`/hailo_stream`), and publishes detection metadata to MQTT:
```text
  videos/sample_video.mp4 (baked into image)
         │
         ▼
    ai_pipeline ──RTSP (/hailo_stream :8554)──▶ ffplay / VLC (TCP)
    (GStreamer + Hailo-8, network_mode: host)
         │
         └──MQTT──▶ mqtt broker (bundled-mqtt :1883 or external TLS broker)
                        │
                        ▼ subscribe
                   db_subscriber ──SQL──▶ postgres (:5432 internal / :5433 host)
                                              ▲
                                              │ SQL
                    dashboard ──HTTP──▶ api ──┘
                    (Streamlit :8501)   (FastAPI :8000)
```

Optional **camera simulation mode (`--profile sim`)** runs `camera_sim` (`mwader/static-ffmpeg:6.1.1`) streaming `videos/sample_video.mp4` in a loop into `rtsp_server` (`bluenviron/mediamtx:1.9.3`) at `rtsp://rtsp_server:8554/mystream`.

> **Port `8554` conflict:** Both `rtsp_server` (`sim` profile) and `ai_pipeline` with `--enable-rtsp` (`hailo` profile, `network_mode: host`) bind host port `8554`. Do not run both profiles simultaneously on the same host without changing one of the RTSP ports.

## Services
| Service | Container | Image / Build | Profile | Port (host:container) | Purpose |
|---|---|---|---|---|---|
| `postgres` | `hailo_db` | `postgres:15` | *(default)* | `${POSTGRES_PORT:-5433}:5432` | Detection database initialized from `rpi_src/db/*.sql*` |
| `db_subscriber` | `hailo_db_subscriber` | `rpi_src/docker/Dockerfile.api` | *(default)* | – | Subscribes to MQTT topic and inserts detections into PostgreSQL (`common.DatabaseManagerPostgre`) |
| `api` | `hailo_api` | `rpi_src/docker/Dockerfile.api` | *(default)* | `8000:8000` | FastAPI backend (`uvicorn`) |
| `dashboard` | `hailo_dashboard` | `rpi_src/docker/Dockerfile.api` | *(default)* | `8501:8501` | Streamlit analytics dashboard (`API_BASE_URL=http://api:8000`) |
| `mqtt` | `hailo_mqtt` | `eclipse-mosquitto:2.0` | `bundled-mqtt` | `${MQTT_PORT:-1883}:1883` | Local authenticated MQTT broker (`allow_anonymous false`, plain TCP) |
| `rtsp_server` | `rtsp_server` | `bluenviron/mediamtx:1.9.3` | `sim` | `8554:8554` | RTSP server for simulated camera input |
| `camera_sim` | `camera_simulator` | `mwader/static-ffmpeg:6.1.1` | `sim` | – | Loops `videos/sample_video.mp4` (`-c copy`) to `rtsp://rtsp_server:8554/mystream` |
| `ai_pipeline` | `detection_pipeline` | `rpi_src/docker/Dockerfile.pipeline` | `hailo` | `host` (`8554` RTSP) | GStreamer + Hailo-8 detection/tracking pipeline, MQTT publisher, RTSP output server |

## Requirements
### Common (all hosts)
- Docker Engine with the Compose plugin (`docker compose`, v2).
- Git LFS installed (`git lfs pull`) so `videos/sample_video.mp4` and `rpi_src/docker/tappas_5.2.0_arm64.tar.gz` are downloaded instead of pointer files.

### Additional requirements for `ai_pipeline` (Raspberry Pi 5 + Hailo-8)
- **Hardware & host driver:** Raspberry Pi 5 (`arm64`) with a Hailo-8 AI HAT+ (26 TOPS) exposing `/dev/hailo0`, running **HailoRT 4.23.0** and matching firmware **`hailo8_fw.4.23.0.bin`**.
- **Disable conflicting native services:** Make sure native `systemd` units (`database_mqtt.service`, `detection_pipeline.service`, `api.service`) are stopped and disabled before starting the Docker stack.
- **Keep versions aligned:** Do not run `sudo apt upgrade` blindly on a working host — kernel driver, HailoRT (`4.23.0`), and TAPPAS (`5.2.0`) versions must match.
- **Build artifacts required before `docker compose build ai_pipeline`:**

| File | Storage | Description |
|---|---|---|
| `rpi_src/docker/tappas_5.2.0_arm64.tar.gz` | Git LFS (`git lfs pull`) | Packaged TAPPAS `5.2.0` runtime libraries, symlinks (including `libgsthailotools.so`, `.so.5`, `.so.5.2.0`, `libgsthailometa.so.3`→`.5.2.0`), `post_processes/`, and `hailo.cpython-311-aarch64-linux-gnu.so` matching the host to avoid `3.31.0` ABI/NMS crashes |
| `rpi_src/docker/hailort_4.23.0_arm64.deb` | Local (not in Git) | HailoRT 4.23.0 userspace package unpacked into the container (matching host firmware `4.23.0`; `postinst` is skipped because Docker has no `systemd`) |
| `models/yolov8m.hef` *(inside image)* | Auto-downloaded at build | INT8-quantized `YOLOv8m` model (~30 MB) compiled for **Hailo-8**, fetched from Hailo Model Zoo `v2.14.0` and verified via SHA-256 in `Dockerfile.pipeline` |

> **Creating `tappas_5.2.0_arm64.tar.gz` on a working RPi host:** Keep all versioned symlink targets (especially `libgsthailotools.so.5` and `libgsthailotools.so.5.2.0`) to prevent dangling links inside the image:
> ```bash
> sudo tar -czf rpi_src/docker/tappas_5.2.0_arm64.tar.gz -C / \
>   usr/lib/aarch64-linux-gnu/gstreamer-1.0/libgsthailotools.so \
>   usr/lib/aarch64-linux-gnu/gstreamer-1.0/libgsthailotools.so.5 \
>   usr/lib/aarch64-linux-gnu/gstreamer-1.0/libgsthailotools.so.5.2.0 \
>   usr/lib/aarch64-linux-gnu/hailo/tappas/post_processes \
>   usr/lib/aarch64-linux-gnu/libgsthailometa.so \
>   usr/lib/aarch64-linux-gnu/libgsthailometa.so.3 \
>   usr/lib/aarch64-linux-gnu/libgsthailometa.so.5 \
>   usr/lib/aarch64-linux-gnu/libgsthailometa.so.5.2.0 \
>   usr/lib/aarch64-linux-gnu/libhailo_cv_singleton.so \
>   usr/lib/aarch64-linux-gnu/libhailo_cv_singleton.so.5 \
>   usr/lib/aarch64-linux-gnu/libhailo_cv_singleton.so.5.2.0 \
>   usr/lib/aarch64-linux-gnu/libhailo_gst_image.so \
>   usr/lib/aarch64-linux-gnu/libhailo_gst_image.so.5 \
>   usr/lib/aarch64-linux-gnu/libhailo_gst_image.so.5.2.0 \
>   usr/lib/aarch64-linux-gnu/libhailo_opencv_utils.so \
>   usr/lib/aarch64-linux-gnu/libhailo_opencv_utils.so.5 \
>   usr/lib/aarch64-linux-gnu/libhailo_opencv_utils.so.5.2.0 \
>   usr/lib/aarch64-linux-gnu/libhailo_tracker.so \
>   usr/lib/aarch64-linux-gnu/libhailo_tracker.so.5 \
>   usr/lib/aarch64-linux-gnu/libhailo_tracker.so.5.2.0 \
>   usr/lib/python3/dist-packages/hailo.cpython-311-aarch64-linux-gnu.so
> sudo chown "$(id -u):$(id -g)" rpi_src/docker/tappas_5.2.0_arm64.tar.gz
> ```
>
> **`entrypoint.sh` fallback:** The container entrypoint (`/app/entrypoint.sh`) skips downloading whenever `/app/hailo-rpi5-examples/resources/models/hailo8/yolov8m.hef` is already baked into the image. If you build without the model or override `HAILO_MODEL_PATH`, set `MODEL_URL` (and optionally `MODEL_SHA256`) in `.env`.

### Where to obtain host drivers, HailoRT, and `yolov8m.hef`
- **Host PCIe driver (`hailort-pcie-driver`) & `hailort_4.23.0_arm64.deb`:** Download the matching `4.23.0` (`arm64`) packages from the **Hailo Developer Zone** (`hailo.ai`, *Software Downloads*). A **free Hailo account registration/login** is required to access those downloads. See also `rpi_src/autosetup_hailo_rpi5.sh` for host setup details, and verify on the host that `hailortcli --version` reports `4.23.0` and the firmware matches (`hailo8_fw.4.23.0.bin`).
- **Model `models/yolov8m.hef` (not `hailov8m.hef`):** Download the `YOLOv8m` HEF compiled specifically for **Hailo-8** (26 TOPS, not Hailo-8L) via the **Hailo Model Zoo** (`hailo-ai/hailo_model_zoo`) or using the resource download script in `hailo-ai/hailo-rpi5-examples` (`25.7.0`), then place it at `models/yolov8m.hef`.

## Fresh Raspberry Pi 5 OS Setup (Host Prerequisites)
Docker runs everything inside containers except the **PCIe kernel driver (`hailo_pci`)** and **Hailo-8 firmware**, which must be installed on the Raspberry Pi OS host so `/dev/hailo0` exists.

Start with **Raspberry Pi OS (64-bit) — Bookworm (Debian 12)** (matches the `debian:bookworm-slim` / Python `3.11` base used by `Dockerfile.pipeline`). Newer major releases may ship incompatible kernel or Python versions. For headless Docker deployment, **Lite (64-bit)** is generally sufficient and saves several GB of SD card space; use **Desktop / Full (64-bit)** only if you need local HDMI/GUI output or a browser on the Pi.

### 1. Install Git, Git LFS, and basic tools

```bash
sudo apt update
sudo apt install -y git git-lfs ca-certificates curl pciutils
git lfs install
```

### 2. Install Docker Engine and the Compose plugin (`docker compose` v2)

Install Docker Engine with the Compose plugin using Docker's official convenience script (alternatively, follow Docker's official APT repository guide for Debian/Raspberry Pi OS if you prefer not piping `curl` into `sh`):

```bash
curl -fsSL [https://get.docker.com](https://get.docker.com) | sh
sudo usermod -aG docker "$USER"
```

Log out and back in (or reconnect over SSH) so the `docker` group takes effect, then verify:

```bash
docker --version
docker compose version
```

### 3. Enable PCIe on Raspberry Pi 5

Enable the PCIe interface by adding the following line under `[all]` in `/boot/firmware/config.txt` (you can also enable PCIe via `sudo raspi-config`):

```ini
dtparam=pciex1
# Optional: enables PCIe Gen 3 speed (default is Gen 2; use only if stable on your setup)
# dtparam=pciex1_gen=3
```

Reboot and check that the Hailo-8 module is visible on the PCIe bus:

```bash
sudo reboot
# after reboot:
lspci | grep -i hailo
```

### 4. Install the Hailo PCIe driver and matching firmware (`4.23.0`)
> **Host vs. container:** On a fresh Raspberry Pi OS host, only **`hailort-pcie-driver` (`4.23.0`)** is required (exposes `/dev/hailo0` with matching firmware). Installing **`hailort_4.23.0_arm64.deb`** on the host is **optional** (useful mainly for `hailortcli` diagnostics), though the `.deb` file itself must still be placed in `rpi_src/docker/` to build `ai_pipeline`.

> **Do not blindly run `sudo apt install hailo-all`** if you need the pinned `4.23.0` + `TAPPAS 5.2.0` container setup — the APT metapackage may pull a different HailoRT/firmware series and trigger `HAILO_UNSUPPORTED_FW_VERSION`. Similarly, if you use `rpi_src/autosetup_hailo_rpi5.sh` instead of manual setup, stop and disable any conflicting native `systemd` services (`database_mqtt.service`, `detection_pipeline.service`, `api.service`) before starting Docker.

1. Register/log in to the [Hailo Developer Zone](https://hailo.ai/) (*Software Downloads*) — a free account is required.
2. Download the matching **`4.23.0`** packages for Linux `arm64`:
   - **`hailort-pcie-driver`** (`4.23.0`, typically includes the DKMS kernel driver and matching `hailo8_fw.4.23.0.bin` firmware),
   - **`hailort_4.23.0_arm64.deb`** (required in `rpi_src/docker/` for building `ai_pipeline`, and optionally installed on the host for `hailortcli`).
3. Ensure build tools and kernel headers are available so DKMS can compile `hailo_pci` (package names can vary by kernel flavor; install the matching headers package if `linux-headers-$(uname -r)` is not found):

```bash
sudo apt install -y build-essential linux-headers-"$(uname -r)"
```

4. Copy the downloaded driver package to the RPi and install it (adjust the filename to match the exact `.deb` you downloaded; accept building/installing DKMS if prompted):

```bash
sudo apt install -y ./hailort-pcie-driver_4.23.0*.deb
```

*(Optional on the host — only needed for `hailortcli`; keep the `.deb` in `rpi_src/docker/` for the Docker build.)*
```bash
sudo apt install -y ./hailort_4.23.0_arm64.deb
```

5. Reboot and verify the driver, device node, and firmware:

```bash
sudo reboot
# after reboot:
ls -l /dev/hailo0
lsmod | grep hailo
dmesg | grep -i hailo | tail -n 20
# Optional (if HailoRT is also installed on the host):
hailortcli fw-control identify
```

You should see `/dev/hailo0`, the loaded `hailo_pci` module, and (when `hailortcli` is installed) firmware version `4.23.0`.

### 5. Clone the repository and fetch LFS files

```bash
git clone [https://github.com/imang212/Bachelor_Thesis.git](https://github.com/imang212/Bachelor_Thesis.git)
cd Bachelor_Thesis
git lfs pull
ls -lh videos/sample_video.mp4 rpi_src/docker/tappas_5.2.0_arm64.tar.gz
```

Confirm both LFS files show full media/archive sizes rather than ~130 B text pointers, then place `rpi_src/docker/hailort_4.23.0_arm64.deb` and `models/yolov8m.hef` in place and continue with [Setup](#setup).

## Setup
### 1. Configure `.env`
```bash
cp .env.example .env
```

Fill in at least the following variables in `.env` (never commit `.env`):

| Variable | Used by |
|---|---|
| `DB_USER`, `DB_PASSWORD`, `DB_NAME` | `postgres` (default DB name `hailo_db`), `db_subscriber`, `api`, `dashboard` |
| `POSTGRES_PORT` *(optional, default `5433`)* | Host port mapped to PostgreSQL container port `5432` |
| `MQTT_PORT` *(optional, default `1883`)* | Host port mapped by the `bundled-mqtt` broker |
| `MQTT_USERNAME`, `MQTT_PASSWORD` | `mqtt` (generates `/mosquitto/config/passwd`), `ai_pipeline`, `db_subscriber` |
| `MQTT_BROKER_HOST`, `MQTT_BROKER_PORT`, `MQTT_TOPIC` | Python services (`ai_pipeline`, `db_subscriber`, `api`) via `common/config.py` |
| `HAILO_MODEL_PATH`, `MODEL_URL`, `MODEL_SHA256` *(optional)* | `entrypoint.sh` fallback download when the `.hef` model is missing |
| `COMPOSE_PROFILES` *(optional)* | e.g. `hailo,bundled-mqtt` so plain `docker compose up -d` starts those profiles automatically |

**Networking note (`DB_HOST` and MQTT host):**
- `DB_HOST` is overridden to `postgres` inside `db_subscriber`, `api`, and `dashboard`. If `.env` sets `DB_PORT=5433` for host connections, ensure containers talk to port `5432` on the `postgres` service.
- `ai_pipeline` runs with `network_mode: host`, so Docker service DNS name `mqtt` does **not** resolve inside `ai_pipeline` — when using `--profile bundled-mqtt`, point `ai_pipeline` at `127.0.0.1` (or the host/Tailscale IP) while bridge-network services like `db_subscriber` use `mqtt` (or use the same external broker for both).

> Database credentials are applied only when the `postgres_data` volume is created for the first time. After changing them, recreate the volume with `docker compose -f rpi_src/docker/docker-compose.yml --env-file .env down -v`.

### 2. Build and start
**Full stack on Raspberry Pi 5 with Hailo-8 (using bundled MQTT):**
```bash
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env \
  --profile hailo --profile bundled-mqtt up -d --build
```
*(Omit `--profile bundled-mqtt` if you connect to an external MQTT/TLS broker.)*

**Without Hailo hardware (any PC — backend + simulated camera + bundled MQTT):**
```bash
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env \
  --profile sim --profile bundled-mqtt up -d --build
```

**Backend only (`postgres`, `db_subscriber`, `api`, `dashboard`):**
```bash
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env up -d --build
```

## Access Endpoints
| Service | Address |
|---|---|
| Streamlit dashboard | `http://localhost:8501` |
| FastAPI Swagger UI | `http://localhost:8000/docs` |
| PostgreSQL (from host) | `localhost:5433` (or `POSTGRES_PORT`) |
| MQTT broker (`bundled-mqtt`) | `localhost:1883` (or `MQTT_PORT`) |
| Hailo pipeline RTSP output (`hailo`) | `rtsp://<RPI_IP>:8554/hailo_stream` (e.g. Tailscale IP) |
| Simulated camera RTSP (`sim`) | `rtsp://localhost:8554/mystream` |

## Verification & Automated Tests
he repository includes `rpi_src/docker/test_stack.sh` to check systemd conflicts, container status/health, PostgreSQL connectivity and tables, MQTT availability, `db_subscriber` logs, FastAPI endpoints, Dashboard-to-API connectivity, and optionally RTSP playback via `ffprobe`:

```bash
# Backend only (postgres, api, dashboard)
./rpi_src/docker/test_stack.sh --backend
# Everything except ai_pipeline (e.g. on PC without Hailo or systemd)
./rpi_src/docker/test_stack.sh --no-pipeline --no-systemd
# Full stack including active RTSP probe (avoid while another client watches the stream)
./rpi_src/docker/test_stack.sh --with-rtsp
```

### View live RTSP output remotely (e.g. via Tailscale)
Force TCP transport and give `ffplay` enough probe time when joining mid-stream:
```bash
ffplay -rtsp_transport tcp -analyzeduration 15000000 -probesize 15000000 \
  rtsp://<RPI_IP>:8554/hailo_stream
```
*(For the `sim` profile camera input, use `rtsp://localhost:8554/mystream`.)*

### Verify image contents (TAPPAS 5.2.0, model & Python binding)
```bash
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env --profile hailo \
  run --rm --no-deps ai_pipeline sh -c '
    set -e
    ls -lh /app/hailo-rpi5-examples/resources/models/hailo8/yolov8m.hef
    gst-inspect-1.0 hailofilter | grep -i version
    python3.11 -c "from hailo import get_roi_from_buffer, HAILO_DETECTION, HAILO_UNIQUE_ID; print(\"HAILO PYTHON OK\")"
  '
```

### Manual service checks
**Check container status and healthchecks:**
```bash
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env ps
```

**Verify FastAPI & PostgreSQL aggregation:**
```bash
curl -s http://localhost:8000/database/status
curl -s "http://localhost:8000/api/timeline?interval=1ME"
```

**Verify bundled MQTT authentication & delivery:**
```bash
# Terminal 1 (subscribe)
docker exec -it hailo_mqtt sh -c \
  'mosquitto_sub -h localhost -p 1883 -u "$MQTT_USERNAME" -P "$MQTT_PASSWORD" -t "#" -v'

# Terminal 2 (publish test message)
docker exec hailo_mqtt sh -c \
  'mosquitto_pub -h localhost -p 1883 -u "$MQTT_USERNAME" -P "$MQTT_PASSWORD" -t "test/check" -m "hello"'
```

**Query the database:**
```bash
docker exec -it hailo_db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c \
  "SELECT class_name, COUNT(DISTINCT track_id) AS unique_tracks, COUNT(*) AS detections
   FROM detections GROUP BY class_name ORDER BY unique_tracks DESC;"'
```

## Using a real IP camera instead of `sample_video.mp4`
1. Set `CAMERA_RTSP_URL` in `.env` (e.g. `rtsp://user:password@192.0.2.20/Stream`).
2. In `rpi_src/docker/docker-compose.yml`, remove `--video-file /app/videos/sample_video.mp4` from the `ai_pipeline` command (optionally keep `--enable-rtsp` to re-stream annotated output).
3. Do not start the `sim` profile if you do not need the simulated camera.

## Useful commands
```bash
# Logs of all services / single service
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env logs -f
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env --profile hailo logs -f ai_pipeline
# Rebuild and recreate only ai_pipeline
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env --profile hailo up -d --build --no-deps ai_pipeline
# Restart a single service
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env restart api
# Stop stack (keeps postgres_data volume) / stop and delete DB volume
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env --profile hailo --profile bundled-mqtt down
docker compose -f rpi_src/docker/docker-compose.yml --env-file .env --profile hailo --profile bundled-mqtt down -v
```

## Troubleshooting
| Problem | Cause / fix |
|---|---|
| `DB_USER is missing in .env` | Variable is missing in `.env`, or `--env-file .env` was omitted. |
| `tar: ... not in gzip format` / `Output tensor ... is not an NMS type` | `tappas_5.2.0_arm64.tar.gz` is still a Git LFS pointer (run `git lfs pull`), or there is a host/container TAPPAS mismatch (`3.31.0` vs `5.2.0`). Ensure all versioned libraries and symlinks are packaged and rebuild `ai_pipeline`. |
| `No such element or plugin 'hailofilter'` | Dangling `libgsthailotools.so` symlink inside the container. Ensure `tappas_5.2.0_arm64.tar.gz` contains `libgsthailotools.so`, `.so.5`, and `.so.5.2.0`. |
| `HAILO_UNSUPPORTED_FW_VERSION` | Host firmware/driver version does not match `hailort_4.23.0_arm64.deb`. Verify host `hailortcli --version` and firmware. |
| `Connection refused` on port `8554` | `detection_pipeline` finished `sample_video.mp4` (`EOS`, ~4:16) and exited because there is no `restart` policy yet, or stopped on error. Check `docker ps -a` and `docker logs detection_pipeline`. |
| `Could not find codec parameters ... unspecified size` / `End of file` | Second or mid-stream RTSP client joined without SPS/PPS or keyframe. Use `-rtsp_transport tcp -analyzeduration 15000000 -probesize 15000000`, recreate `ai_pipeline`, or add `key-int-max=30`, `config-interval=1`, and `set_shared(True)` in the pipeline RTSP server. |
| `Connection error: timed out` in `detection_pipeline` | MQTT broker not running (`--profile bundled-mqtt` not enabled) or `ai_pipeline` (`network_mode: host`) points to Docker DNS name `mqtt` instead of `127.0.0.1`. |
| `curl` / `sha256sum` fails while fetching `yolov8m.hef` | Build host has no internet access or the remote Model Zoo URL changed. Check network connectivity or override `HAILO_MODEL_URL` / `HAILO_MODEL_SHA256` via `--build-arg`. |
| Native `systemd` conflict | Stop/disable `database_mqtt.service`, `detection_pipeline.service`, and `api.service` on the RPi host. |
| Changed `DB_PASSWORD`, login fails | Old credentials remain in `postgres_data`. Recreate volume with `down -v`. |
| `.Xauthority` error on headless host | Create `~/.Xauthority` (`touch ~/.Xauthority`) or comment out the `.Xauthority` volume in `ai_pipeline`. |

## Folder layout
```text
Bachelor_Thesis/
├── .env                                    # local environment variables (not in git)
├── models/
│   └── yolov8m.hef                         # INT8 Hailo-8 model (local, not in git)
├── videos/
│   └── sample_video.mp4                    # default test video (tracked via Git LFS)
└── rpi_src/
    └── docker/
        ├── docker-compose.yml              # full stack definition (profiles: hailo, sim, bundled-mqtt)
        ├── Dockerfile.pipeline             # HailoRT 4.23.0 + TAPPAS 5.2.0 + GStreamer (Python 3.11)
        ├── Dockerfile.api                  # shared image for api, dashboard, and db_subscriber
        ├── api_requirements.txt            # Python dependencies for API, dashboard & DB subscriber
        ├── entrypoint.sh                   # activates venv, optional MODEL_URL/SHA256 fallback
        ├── test_stack.sh                   # automated integration checks across stack modes
        ├── hailort_4.23.0_arm64.deb        # HailoRT 4.23.0 deb (local build artifact, not in git)
        ├── tappas_5.2.0_arm64.tar.gz       # packaged TAPPAS 5.2.0 + hailo python lib
        └── README.md                       # this guide
```