#!/usr/bin/env bash
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
LOOP_DIR="$REPO_ROOT/.studio/loop"
mkdir -p "$LOOP_DIR"

HOURS="${1:-24}"
INTERVAL_SEC="${2:-900}"
START_EPOCH="$(date +%s)"
END_EPOCH=$(( START_EPOCH + HOURS * 3600 ))

rm -f "$LOOP_DIR/STOP"

while [ "$(date +%s)" -lt "$END_EPOCH" ]; do
    if [ -f "$LOOP_DIR/STOP" ]; then
        echo "[WATCHDOG] STOP file detected, exiting cleanly." >> "$LOOP_DIR/watchdog.log"
        exit 0
    fi
    NOW_EPOCH="$(date +%s)"
    REM_SECS=$(( END_EPOCH - NOW_EPOCH ))
    if [ "$REM_SECS" -le 30 ]; then
        break
    fi
    REM_HOURS="$(python3 -c "print(round($REM_SECS / 3600.0, 3))")"
    echo "[WATCHDOG $(date -u +%FT%TZ)] Starting autonomous_loop.py for ${REM_HOURS}h (interval=${INTERVAL_SEC}s)" >> "$LOOP_DIR/watchdog.log"
    python3 "$SCRIPT_DIR/autonomous_loop.py" start --hours "$REM_HOURS" --interval-sec "$INTERVAL_SEC" >> "$LOOP_DIR/watchdog.log" 2>&1
    EXIT_CODE=$?
    echo "[WATCHDOG $(date -u +%FT%TZ)] Loop exited with code=$EXIT_CODE" >> "$LOOP_DIR/watchdog.log"
    if [ -f "$LOOP_DIR/STOP" ] || [ "$EXIT_CODE" -eq 0 ] || [ "$EXIT_CODE" -eq 2 ]; then
        break
    fi
    sleep 30
done

echo "[WATCHDOG $(date -u +%FT%TZ)] Completed 24h watch window." >> "$LOOP_DIR/watchdog.log"
