#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:?Usage: capture_screenshots.sh <VisualTimer.app> <out_dir> [locales]}"
OUT_DIR="${2:?Usage: capture_screenshots.sh <VisualTimer.app> <out_dir> [locales]}"
LOCALES_INPUT="${3:-en-US}"
BUNDLE_ID="com.orehruoy.visualtimer"
ALL_LOCALES="en,es-ES,es-419,de,fr,it,ja,ko,pt-BR,nl,zh-Hant"

log() {
  echo "[$(date -u +%H:%M:%S)] $*"
}

run_timeout() {
  local secs="$1"
  shift
  perl -e '
    my $t = shift @ARGV;
    $SIG{ALRM} = sub { kill "TERM", $pid if $pid; sleep 1; kill "KILL", $pid if $pid; exit 124; };
    alarm $t;
    $pid = fork();
    die "fork failed: $!" unless defined $pid;
    if ($pid == 0) { exec @ARGV; die "exec failed: $!"; }
    waitpid($pid, 0);
    alarm 0;
    exit($? >> 8);
  ' "$secs" "$@"
}

if [ "$LOCALES_INPUT" = "all" ] || [ "$LOCALES_INPUT" = "ALL" ]; then
  LOCALES_CSV="$ALL_LOCALES"
else
  LOCALES_CSV="$LOCALES_INPUT"
fi

mkdir -p "$OUT_DIR"

log "Listing available iOS simulators..."
DEVICE_LINES="$(python3 - <<'PY'
import json, subprocess, sys

data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
iphones = []
ipads = []

for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime:
        continue
    for d in devices:
        if not d.get("isAvailable"):
            continue
        name = d.get("name", "")
        udid = d.get("udid", "")
        if "iPhone" in name:
            prio = 0
            if "Pro Max" in name:
                prio = 3
            elif "Pro" in name:
                prio = 2
            elif "Plus" in name:
                prio = 1
            iphones.append((runtime, prio, name, udid))
        elif "iPad" in name:
            prio = 0
            if "13-inch" in name:
                prio = 3
            elif "12.9-inch" in name:
                prio = 2
            elif "Pro" in name:
                prio = 1
            ipads.append((runtime, prio, name, udid))

if not iphones:
    sys.exit("No available iPhone simulator found")
if not ipads:
    sys.exit("No available iPad simulator found")

iphones.sort(key=lambda x: (x[1], x[0], x[2]), reverse=True)
ipads.sort(key=lambda x: (x[1], x[0], x[2]), reverse=True)

for slug, pick in [("iphone", iphones[0]), ("ipad", ipads[0])]:
    runtime, _prio, name, udid = pick
    os_ver = runtime.split("SimRuntime.")[-1]
    print(f"{slug}|{udid}|{name}|{os_ver}")
PY
)"

SUMMARY_FILE="$OUT_DIR/summary.txt"
{
  echo "VisualTimer Simulator Screenshot Summary"
  echo "========================================"
  echo "Locales requested: $LOCALES_CSV"
  echo ""
  echo "Selected Simulators:"
} > "$SUMMARY_FILE"

IFS=',' read -r -a LOCALE_ARR <<< "$LOCALES_CSV"

for raw_loc in "${LOCALE_ARR[@]}"; do
  loc="$(echo "$raw_loc" | xargs)"
  if [ "$loc" = "ru" ] || [ "$loc" = "ru-RU" ]; then
    echo "ERROR: Russian locale '$loc' is not allowed." >&2
    exit 1
  fi
done

while IFS='|' read -r SLUG UDID NAME OS_VER; do
  [ -z "$UDID" ] && continue
  log "=== Booting $NAME ($OS_VER) [$UDID] ==="
  echo "- $SLUG: $NAME ($OS_VER) [$UDID]" >> "$SUMMARY_FILE"

  run_timeout 60 xcrun simctl boot "$UDID" >/dev/null 2>&1 || true

  log "Waiting for bootstatus (480s max)..."
  if ! run_timeout 480 xcrun simctl bootstatus "$UDID" -b; then
    log "bootstatus timed out or returned non-zero; checking simulator state..."
    xcrun simctl list devices | grep "$UDID" || true
  fi

  log "Applying clean 9:41 status bar override (15s max)..."
  run_timeout 15 xcrun simctl status_bar "$UDID" override     --time "9:41"     --batteryState charged     --batteryLevel 100     --wifiBars 3     --cellularBars 4 >/dev/null 2>&1 || log "status_bar override skipped/timed out (continuing)"

  log "Installing app on $NAME..."
  run_timeout 120 xcrun simctl install "$UDID" "$APP_PATH"

  for raw_loc in "${LOCALE_ARR[@]}"; do
    LOC="$(echo "$raw_loc" | xargs)"
    [ -z "$LOC" ] && continue
    APPLE_LANG="$LOC"
    if [ "$LOC" = "en-US" ]; then
      APPLE_LANG="en"
    fi

    LOC_DIR="$OUT_DIR/$LOC"
    mkdir -p "$LOC_DIR"

    for PAIR in "01-setup:setup" "02-running:running" "03-settings:settings"; do
      FILE_TAG="${PAIR%%:*}"
      SCREEN="${PAIR##*:}"
      OUT_PNG="$LOC_DIR/${SLUG}-${FILE_TAG}.png"

      log "Launching $SCREEN ($LOC) on $SLUG..."
      run_timeout 15 xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
      run_timeout 120 xcrun simctl launch "$UDID" "$BUNDLE_ID"         -AppleLanguages "($APPLE_LANG)"         -AppleLocale "$LOC"         --screenshot-screen "$SCREEN"         --screenshot-seconds 1500         --screenshot-elapsed 450         --screenshot-preset-index 2 >/dev/null

      sleep 6
      log "Capturing $OUT_PNG..."
      run_timeout 90 xcrun simctl io "$UDID" screenshot --type=png "$OUT_PNG"
      log "Captured $OUT_PNG ($(wc -c < "$OUT_PNG" | tr -d ' ') bytes)"
    done
  done

  log "Shutting down $NAME..."
  run_timeout 30 xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
done <<< "$DEVICE_LINES"

python3 - "$OUT_DIR" "$SUMMARY_FILE" <<'PY'
import struct, sys
from pathlib import Path

out_dir = Path(sys.argv[1])
summary = Path(sys.argv[2])

lines = ["", "Captured PNGs:"]
pngs = sorted(out_dir.rglob("*.png"))
if not pngs:
    sys.exit("ERROR: No PNG screenshots were captured!")

for p in pngs:
    data = p.read_bytes()
    if len(data) < 26 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        sys.exit(f"ERROR: Invalid PNG {p}")
    w, h = struct.unpack(">II", data[16:24])
    rel = p.relative_to(out_dir)
    lines.append(f"- {rel}: {w}x{h} ({len(data)} bytes)")

with summary.open("a", encoding="utf-8") as fh:
    fh.write("\n".join(lines) + "\n")
PY

cat "$SUMMARY_FILE"
