#!/usr/bin/env bash
set -euo pipefail

PROJECT_PATH="${1:?Usage: capture_screenshots.sh <VisualTimer.xcodeproj> <out_dir> [locales]}"
OUT_DIR="${2:?Usage: capture_screenshots.sh <VisualTimer.xcodeproj> <out_dir> [locales]}"
LOCALES_INPUT="${3:-en-US}"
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

# Ensure VisualTimerScreenshots.xcscheme has StoreKitConfigurationFileReference in LaunchAction
SCHEME_FILE="$PROJECT_PATH/xcshareddata/xcschemes/VisualTimerScreenshots.xcscheme"
if [ -f "$SCHEME_FILE" ]; then
  log "Checking StoreKitConfigurationFileReference in $SCHEME_FILE..."
  grep -n "StoreKitConfigurationFileReference" "$SCHEME_FILE" || true
fi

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
            prio = 3 if "Pro Max" in name else (2 if "Pro" in name else (1 if "Plus" in name else 0))
            iphones.append((runtime, prio, name, udid))
        elif "iPad" in name:
            prio = 3 if "13-inch" in name else (2 if "12.9-inch" in name else (1 if "Pro" in name else 0))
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
  log "=== Preparing $NAME ($OS_VER) [$UDID] ==="
  echo "- $SLUG: $NAME ($OS_VER) [$UDID]" >> "$SUMMARY_FILE"

  # Pre-boot and apply 9:41 status bar override (xcodebuild test will wait for full readiness)
  run_timeout 60 xcrun simctl boot "$UDID" >/dev/null 2>&1 || true

  for raw_loc in "${LOCALE_ARR[@]}"; do
    LOC="$(echo "$raw_loc" | xargs)"
    [ -z "$LOC" ] && continue
    LOC_DIR="$OUT_DIR/$LOC"
    mkdir -p "$LOC_DIR"

    XCRESULT="build/xcresults/${SLUG}-${LOC}.xcresult"
    EXPORT_DIR="build/xcresults/${SLUG}-${LOC}-attachments"
    rm -rf "$XCRESULT" "$EXPORT_DIR"
    mkdir -p "build/xcresults"

    log "Applying 9:41 status bar override on $SLUG (15s max)..."
    run_timeout 15 xcrun simctl status_bar "$UDID" override       --time "9:41"       --batteryState charged       --batteryLevel 100       --wifiBars 3       --cellularBars 4 >/dev/null 2>&1 || true

    log "Running VisualTimerUITests on $SLUG ($LOC) with VisualTimer.storekit..."
    # Retry only when Xcode temporarily cannot find the selected Simulator.
    # Compilation errors and actual test failures still fail immediately.
    XCODE_LOG="build/xcresults/$SLUG-$LOC-xcodebuild.log"
    for ATTEMPT in 1 2 3; do
      set +e
      TEST_RUNNER_SCREENSHOT_LOCALE="$LOC" xcodebuild test       -project "$PROJECT_PATH"       -scheme VisualTimerScreenshots       -destination "platform=iOS Simulator,id=$UDID"       -derivedDataPath build/ScreenshotDerivedData       -resultBundlePath "$XCRESULT"       -only-testing:VisualTimerUITests/ScreenshotUITests/testCaptureScreenshots       CODE_SIGNING_ALLOWED=NO 2>&1 | tee "$XCODE_LOG"
      TEST_STATUS=$?
      set -e
      if [ "$TEST_STATUS" -eq 0 ]; then
        break
      fi
      if [ "$ATTEMPT" -eq 3 ] || ! grep -q "Unable to find a device matching the provided destination specifier" "$XCODE_LOG"; then
        exit "$TEST_STATUS"
      fi
      log "Simulator $NAME was unavailable; recovering and retrying screenshot capture..."
      sleep $((ATTEMPT * 10))
      run_timeout 30 xcrun simctl list devices available || true
      run_timeout 60 xcrun simctl boot "$UDID" >/dev/null 2>&1 || true
      run_timeout 120 xcrun simctl bootstatus "$UDID" || true
      run_timeout 15 xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
      rm -rf "$XCRESULT"
    done

    log "Exporting attachments from $XCRESULT..."
    xcrun xcresulttool export attachments --path "$XCRESULT" --output-path "$EXPORT_DIR"

    python3 - "$EXPORT_DIR" "$LOC_DIR" "$SLUG" <<'PY'
import json, shutil, sys
from pathlib import Path

export_dir = Path(sys.argv[1])
loc_dir = Path(sys.argv[2])
slug = sys.argv[3]

manifest_path = export_dir / "manifest.json"
if not manifest_path.exists():
    sys.exit(f"ERROR: manifest.json not found in {export_dir}")

manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
expected = {"01-setup", "02-running", "03-settings", "04-highlights"}
found = set()

for test_entry in manifest:
    for att in test_entry.get("attachments", []):
        suggested = att.get("suggestedHumanReadableName", "")
        exported_name = att.get("exportedFileName", "")
        if not exported_name:
            continue
        src = export_dir / exported_name
        if not src.exists():
            continue
        for key in expected:
            if suggested.startswith(key):
                dst = loc_dir / f"{slug}-{key}.png"
                shutil.copy2(src, dst)
                found.add(key)
                print(f"Exported {dst} from {exported_name} ({suggested})")

missing = expected - found
if missing:
    sys.exit(f"ERROR: Missing exported screenshots for {slug}: {sorted(missing)}")
PY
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
