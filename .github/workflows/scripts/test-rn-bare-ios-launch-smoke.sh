#!/bin/bash
# iOS 27 UIScene launch smoke for test-rn-bare (RN CLI fixture).
# Requires a prior yarn test-rn-bare:ios:build in this checkout (ios/ + Release compile graph).
# simctl-only — no Simulator.app / Device Hub.
#
# Probe mode (RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1): this script never reads the
# build script's DerivedData (that one holds the Release build, which has no
# embedded JS bundle). It runs its own Debug xcodebuild against the workspace,
# so the app it launches is probe-built only because the preceding probe
# `yarn test-rn-bare:ios:build` left a probe Pods project behind. Probe mode
# therefore (a) asserts that Pods state, (b) builds into its own wiped
# DerivedData (RNFB_TEST_RN_BARE_LAUNCH_DERIVED_DATA) and launches only from
# there, never from a stale default-DerivedData app, and (c) adds the facade
# load and configure assertions in lib/rn-bare-probe-launch-assertions.sh.
# Flag off keeps the original build, lookup, and assertions unchanged.
set -euo pipefail

cd "$(dirname "$0")/../../.."

REPO_ROOT="$(pwd)"
# shellcheck source=../../../scripts/e2e/lib/ios-simulator-helpers.sh
source "${REPO_ROOT}/scripts/e2e/lib/ios-simulator-helpers.sh"
# shellcheck source=../../../scripts/e2e/lib/e2e-run-record.sh
source "${REPO_ROOT}/scripts/e2e/lib/e2e-run-record.sh"

log() {
  echo "[test-rn-bare-ios-launch-smoke] $*"
}

fail() {
  log "ERROR: $*"
  exit 1
}

# shellcheck source=lib/rn-bare-probe-launch-assertions.sh
source "${REPO_ROOT}/.github/workflows/scripts/lib/rn-bare-probe-launch-assertions.sh"

# Default off: the shipped path is unchanged.
PROBE_DYNAMIC_FIREBASE="${RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE:-0}"

BUNDLE_ID="${RNFB_TEST_RN_BARE_BUNDLE_ID:-com.invertase.testrnbare}"
PROCESS_NAME="${RNFB_TEST_RN_BARE_PROCESS:-testrnbare}"
WORKSPACE="${RNFB_TEST_RN_BARE_WORKSPACE:-test-rn-bare/ios/testrnbare.xcworkspace}"
SCHEME="${RNFB_TEST_RN_BARE_SCHEME:-testrnbare}"
SIM_NAME="${RNFB_TEST_RN_BARE_IOS27_DEVICE:-iPhone 18 Pro}"
METRO_PORT="${RNFB_TEST_RN_BARE_METRO_PORT:-8081}"
TMP_ROOT="${TMPDIR:-/tmp}"
TMP_ROOT="${TMP_ROOT%/}"
TMP_ROOT="${TMP_ROOT:-/tmp}"
METRO_LOG="${RNFB_TEST_RN_BARE_METRO_LOG:-${TMP_ROOT}/test-rn-bare-launch-smoke-metro.log}"
APP_LOG="${RNFB_TEST_RN_BARE_LAUNCH_LOG:-${TMP_ROOT}/test-rn-bare-launch-smoke.log}"
# Same stem as APP_LOG so a TMP/env override and the CI artifact path stay aligned.
SCREENSHOT="${APP_LOG%.log}.png"
XCODEBUILD_LOG="${RNFB_TEST_RN_BARE_LAUNCH_XCODEBUILD_LOG:-${TMP_ROOT}/test-rn-bare-launch-smoke-xcodebuild.log}"
# SceneDelegate appends RNFB_SMOKE_* lines to tmp/rnfb-smoke-report.txt in the
# app's data container once its scene is active and its window is key. Unlike
# UIKit's own log lines (or simctl launch --stderr, which some CI hosts never
# create) it does not depend on anything outside the app. A copy is kept next to
# APP_LOG for the CI artifact.
APP_REPORT_COPY="${APP_LOG}.report.txt"
APP_REPORT_FILE=""
# UIKit's key-window/sceneOfRecord lines can land just before the scene
# activates and the app writes its report, so wait this long for it.
APP_REPORT_GRACE_SEC="${RNFB_TEST_RN_BARE_APP_REPORT_GRACE_SEC:-10}"
# Cap for key-window + sceneOfRecord poll after launch (replaces fixed sleep 10).
KEY_WINDOW_WAIT_SEC="${RNFB_TEST_RN_BARE_KEY_WINDOW_WAIT_SEC:-60}"
PODS_PBXPROJ="test-rn-bare/ios/Pods/Pods.xcodeproj/project.pbxproj"
LAUNCH_DERIVED_DATA=""
# React warning-level os_log (com.facebook.react.log / javascript) is OS_LOG_TYPE_INFO.
LOG_LEVEL="info"
if [[ "$PROBE_DYNAMIC_FIREBASE" == "1" ]]; then
  LAUNCH_DERIVED_DATA="${RNFB_TEST_RN_BARE_LAUNCH_DERIVED_DATA:-${TMP_ROOT}/test-rn-bare-launch-derived-data-dynamic-firebase}"
  # FirebaseCore's configure marker is a debug-level log.
  LOG_LEVEL="debug"
fi

if [[ ! -d "$WORKSPACE" ]]; then
  fail "missing ${WORKSPACE} — run yarn test-rn-bare:ios:build first"
fi

# Set once the log stream is started; cleanup() reaps it so a failure between
# the stream start and the normal kill (e.g. simctl launch under set -e) does
# not leave `log stream` running.
LOG_PID=""

cleanup() {
  local udid="$1"
  local metro_pid="$2"
  xcrun simctl terminate "$udid" "$BUNDLE_ID" 2>/dev/null || true
  if [[ -n "${LOG_PID:-}" ]]; then
    kill "$LOG_PID" 2>/dev/null || true
    wait "$LOG_PID" 2>/dev/null || true
    LOG_PID=""
  fi
  # Only the Metro this script started (subshell, yarn, node) — never whatever else
  # listens on the port.
  local tree
  tree="$(e2e_pid_tree "$metro_pid")"
  if [[ -n "$tree" ]]; then
    # shellcheck disable=SC2086
    kill $tree 2>/dev/null || true
    sleep 1
    # shellcheck disable=SC2086
    kill -9 $tree 2>/dev/null || true
  fi
}

if [[ "$PROBE_DYNAMIC_FIREBASE" == "1" ]]; then
  log "probe mode ON (RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1)"
  rnfb_probe_launch_assert_probe_pods "$PODS_PBXPROJ"
  if [[ -z "$LAUNCH_DERIVED_DATA" || "$LAUNCH_DERIVED_DATA" == "/" ]]; then
    fail "refusing to delete launch DerivedData path '${LAUNCH_DERIVED_DATA}'"
  fi
  # Same rule as the probe build: a surviving temp path from another checkout
  # is not evidence for this one.
  rm -rf "$LAUNCH_DERIVED_DATA"
  log "removed launch DerivedData at ${LAUNCH_DERIVED_DATA} before xcodebuild"
fi

UDID="$(rnfb_ensure_ios_simulator_udid "$SIM_NAME")"
log "simulator udid=${UDID} name=\"${SIM_NAME}\" runtime=$(rnfb_ios_sim_runtime_label)"

for holder in $(e2e_port_listener_pids "$METRO_PORT"); do
  fail "Metro port :${METRO_PORT} is held by $(e2e_pid_describe "$holder") — not started by this smoke, so it is not killed. Stop it, or set RNFB_TEST_RN_BARE_METRO_PORT to a free port."
done
: >"$METRO_LOG"
(
  cd test-rn-bare
  RCT_METRO_PORT="$METRO_PORT" CI=1 yarn start --port "$METRO_PORT" --client-logs >>"$METRO_LOG" 2>&1
) &
METRO_PID=$!
trap 'cleanup "$UDID" "$METRO_PID"' EXIT

metro_ready=0
for _ in $(seq 1 120); do
  if curl -sf "http://127.0.0.1:${METRO_PORT}/status" | grep -q 'packager-status:running'; then
    metro_ready=1
    break
  fi
  if ! kill -0 "$METRO_PID" 2>/dev/null; then
    tail -40 "$METRO_LOG" >&2
    fail "Metro exited before becoming ready"
  fi
  sleep 1
done
[[ "$metro_ready" -eq 1 ]] || fail "Metro did not become ready on :${METRO_PORT}"

HOST_ARCH="$(uname -m)"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null

log "xcodebuild Debug (simulator ${UDID}, log: ${XCODEBUILD_LOG})"
derived_data_args=()
if [[ -n "$LAUNCH_DERIVED_DATA" ]]; then
  derived_data_args=(-derivedDataPath "$LAUNCH_DERIVED_DATA")
fi
set +e
xcodebuild \
  ARCHS="$HOST_ARCH" \
  ONLY_ACTIVE_ARCH=YES \
  CC=clang CPLUSPLUS=clang++ \
  -workspace "$WORKSPACE" \
  -scheme "$SCHEME" \
  ${derived_data_args[@]+"${derived_data_args[@]}"} \
  -configuration Debug \
  -destination "id=${UDID}" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build 2>&1 | tee "$XCODEBUILD_LOG"
xcodebuild_status=${PIPESTATUS[0]}
set -e
[[ "$xcodebuild_status" -eq 0 ]] || fail "xcodebuild Debug failed (exit ${xcodebuild_status})"

if [[ -n "$LAUNCH_DERIVED_DATA" ]]; then
  APP="$(
    find "${LAUNCH_DERIVED_DATA}/Build/Products/Debug-iphonesimulator" \
      -maxdepth 1 -name '*.app' 2>/dev/null | head -1
  )"
  [[ -n "$APP" && -d "$APP" ]] || fail "could not find Debug-iphonesimulator .app under ${LAUNCH_DERIVED_DATA}"
  rnfb_probe_launch_assert_framework_embedded "$APP"
  rnfb_probe_launch_assert_facade_referenced "$APP"
else
  APP="$(
    find "${HOME}/Library/Developer/Xcode/DerivedData"/testrnbare-*/Build/Products/Debug-iphonesimulator \
      -maxdepth 1 -name '*.app' 2>/dev/null | head -1
  )"
  [[ -n "$APP" && -d "$APP" ]] || fail "could not find Debug-iphonesimulator .app under DerivedData/testrnbare-*"
fi

xcrun simctl install "$UDID" "$APP"

: >"$APP_LOG"
xcrun simctl spawn "$UDID" log stream --level "$LOG_LEVEL" --style compact \
  --predicate "process == \"${PROCESS_NAME}\" OR subsystem == \"com.apple.runtime-issues\" OR eventMessage CONTAINS[c] \"EvaluateRuntimeIssueForNoSceneLifecycleAdoption\"" \
  >>"$APP_LOG" 2>&1 &
LOG_PID=$!
if [[ "$PROBE_DYNAMIC_FIREBASE" == "1" ]]; then
  # The configure marker is the first thing the probe checks, and a fixed sleep
  # can miss it on a cold simulator. `log stream` prints its "Filtering the log
  # data using" header once it is attached, so wait for that (up to ~10 s).
  log_stream_ready=0
  for _ in $(seq 1 20); do
    if grep -Fq 'Filtering the log data using' "$APP_LOG"; then
      log_stream_ready=1
      break
    fi
    if ! kill -0 "$LOG_PID" 2>/dev/null; then
      break
    fi
    sleep 0.5
  done
  if [[ "$log_stream_ready" -ne 1 ]]; then
    fail "log stream never reported ready within 10 s (no 'Filtering the log data using' header in ${APP_LOG}); the configure marker could be missed"
  fi
else
  sleep 1
fi

xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
rm -f "$APP_REPORT_COPY"
if app_data_dir="$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data 2>/dev/null)" && [[ -d "$app_data_dir" ]]; then
  APP_REPORT_FILE="${app_data_dir}/tmp/rnfb-smoke-report.txt"
  rm -f "$APP_REPORT_FILE"
else
  log "WARN: simctl get_app_container ${BUNDLE_ID} data failed; the app report cannot be read"
fi
# simctl prints "<bundle id>: <pid>". Simulator apps are host processes, so the
# pid also works with kill -0 and lsof on the runner.
if [[ "$PROBE_DYNAMIC_FIREBASE" == "1" ]]; then
  # -FIRDebugEnabled turns on FirebaseCore debug logging (soft I-COR check).
  # Pass args after `--` so simctl delivers them as process argv (not as simctl flags).
  launch_output="$(xcrun simctl launch "$UDID" "$BUNDLE_ID" -- -FIRDebugEnabled)"
else
  launch_output="$(xcrun simctl launch "$UDID" "$BUNDLE_ID")"
fi
APP_PID="${launch_output##*: }"
LAUNCHED_AT=$SECONDS

app_alive() {
  [[ "$APP_PID" =~ ^[0-9]+$ ]] && kill -0 "$APP_PID" 2>/dev/null
}

# On some self-hosted runners `log stream` attaches late or drops the launch
# burst: the app runs, but the stream holds none of its UIKit lines. Markers are
# looked up in the stream and, once written, in a retrospective log show.
RETRO_SHOW_LOG="${APP_LOG}.show.txt"
rm -f "$RETRO_SHOW_LOG"
launch_logs() {
  cat "$APP_LOG" "$RETRO_SHOW_LOG" 2>/dev/null | grep -Ev '^Filtering the log data using' || true
}

# Poll for key-window + sceneOfRecord instead of a fixed sleep 10 — cold sims
# often need longer; warm ones finish early.
SCENE_OF_RECORD="sceneOfRecord: sceneID: sceneID:${BUNDLE_ID}-default"
SCENE_IPS_PATTERN='UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption|NoSceneLifecycleAdoption'
APP_REPORT_PREFIX='RNFB_SMOKE_KEY_WINDOW '
app_report_seen() {
  [[ -n "$APP_REPORT_FILE" ]] && grep -Fq "$APP_REPORT_PREFIX" "$APP_REPORT_FILE" 2>/dev/null
}
app_report_state() {
  if [[ -n "$APP_REPORT_FILE" && -f "$APP_REPORT_FILE" ]]; then
    printf '%s bytes: %s' "$(wc -c <"$APP_REPORT_FILE" | tr -d ' ')" "$(head -5 "$APP_REPORT_FILE" | tr '\n' '|')"
  else
    printf 'missing'
  fi
}
key_window_seen=0
scene_seen=0
app_exited=0
poll_deadline=$((SECONDS + KEY_WINDOW_WAIT_SEC))
while (( SECONDS < poll_deadline )); do
  if grep -Fq 'Window did become application key' "$APP_LOG"; then
    key_window_seen=1
  fi
  if grep -Fq "$SCENE_OF_RECORD" "$APP_LOG"; then
    scene_seen=1
  fi
  if [[ "$key_window_seen" -eq 1 && "$scene_seen" -eq 1 ]]; then
    break
  fi
  # Leave a moment for a runtime-issue line that lands right after activation.
  if app_report_seen && (( SECONDS - LAUNCHED_AT >= 3 )); then
    break
  fi
  if grep -Eiq "$SCENE_IPS_PATTERN" <<<"$(launch_logs)"; then
    break
  fi
  if [[ "$APP_PID" =~ ^[0-9]+$ ]] && ! app_alive; then
    app_exited=1
    break
  fi
  sleep 0.5
done
if ! app_report_seen && [[ "$app_exited" -eq 0 ]] && app_alive; then
  report_deadline=$((SECONDS + APP_REPORT_GRACE_SEC))
  while (( SECONDS < report_deadline )) && ! app_report_seen && app_alive; do
    sleep 0.5
  done
fi
log "app report file (${APP_REPORT_FILE:-unknown}): $(app_report_state)"
if [[ -n "$APP_REPORT_FILE" && -f "$APP_REPORT_FILE" ]]; then
  cp "$APP_REPORT_FILE" "$APP_REPORT_COPY" || true
fi
if [[ "$PROBE_DYNAMIC_FIREBASE" == "1" ]]; then
  # Map the images while the app is still running. Asserted below.
  rnfb_probe_launch_capture_loaded_images "$APP_PID"
fi
if ! kill -0 "$LOG_PID" 2>/dev/null; then
  log "WARN: log stream exited before the poll ended"
fi
kill "$LOG_PID" 2>/dev/null || true
wait "$LOG_PID" 2>/dev/null || true
LOG_PID=""

if ! grep -Fq 'Window did become application key' "$APP_LOG" || ! grep -Fq "$SCENE_OF_RECORD" "$APP_LOG"; then
  log "log stream missed launch markers; reading them back with log show → ${RETRO_SHOW_LOG}"
  show_minutes=$(( (SECONDS - LAUNCHED_AT) / 60 + 2 ))
  show_status=0
  xcrun simctl spawn "$UDID" log show --info --debug --style compact --last "${show_minutes}m" \
    --predicate "process == \"${PROCESS_NAME}\" OR subsystem == \"com.apple.runtime-issues\" OR eventMessage CONTAINS[c] \"EvaluateRuntimeIssueForNoSceneLifecycleAdoption\"" \
    >"$RETRO_SHOW_LOG" 2>&1 || show_status=$?
  log "log show exit ${show_status}, $(wc -l <"$RETRO_SHOW_LOG" | tr -d ' ') lines"
fi

all_launch_logs="$(launch_logs)"
if grep -Eiq "$SCENE_IPS_PATTERN" <<<"$all_launch_logs"; then
  fail "scene lifecycle runtime issue detected — see ${APP_LOG} and ${RETRO_SHOW_LOG}"
fi

key_window_logged=0
scene_logged=0
if grep -Fq 'Window did become application key' <<<"$all_launch_logs"; then
  key_window_logged=1
fi
if grep -Fq "$SCENE_OF_RECORD" <<<"$all_launch_logs"; then
  scene_logged=1
fi

app_report="$(grep -F "$APP_REPORT_PREFIX" "$APP_REPORT_COPY" 2>/dev/null | head -1 || true)"
pass_note=""
if [[ -n "$app_report" ]]; then
  log "app report: ${app_report}"
  if [[ "$app_report" != *" connectedScenes=1 "* || "$app_report" != *"sceneRole=UIWindowSceneSessionRoleApplication"* ]]; then
    fail "expected one connected application scene with a key window, app reported: ${app_report} — see ${APP_REPORT_COPY}"
  fi
  pass_note="app reported a key window in its only scene"
  if [[ "$key_window_logged" -eq 0 || "$scene_logged" -eq 0 ]]; then
    log "note: the unified log did not keep the UIKit key-window/sceneOfRecord lines (key=${key_window_logged} scene=${scene_logged}); the app's own report is authoritative"
  fi
elif [[ "$key_window_logged" -eq 1 && "$scene_logged" -eq 1 ]]; then
  log "WARN: no ${APP_REPORT_PREFIX}line in the app report ($(app_report_state)); passing on the UIKit key-window and sceneOfRecord lines"
  pass_note="UIKit logged a key window and sceneOfRecord; no app report"
elif [[ "$key_window_logged" -eq 1 ]]; then
  fail "expected single-scene sceneOfRecord not observed and no app report — see ${APP_LOG} and ${APP_REPORT_COPY}"
else
  # Before the EXIT trap terminates the app. A failed screenshot must not replace this error.
  if ! xcrun simctl io "$UDID" screenshot "$SCREENSHOT"; then
    log "WARN: screenshot failed (${SCREENSHOT})"
  else
    log "screenshot ${SCREENSHOT}"
  fi
  exit_note=""
  if [[ "$app_exited" -eq 1 ]] || { [[ "$APP_PID" =~ ^[0-9]+$ ]] && ! app_alive; }; then
    exit_note=" (app process ${APP_PID:-?} exited)"
  fi
  firebase_hint="$(
    grep -Ei 'Firebase|FIRApp|GOOGLE_APP_ID|FirebaseApp\.configure|Configuration fails|terminated due to signal|abort\(\)' <<<"$all_launch_logs" \
      | grep -Fv 'com.facebook.react.log:javascript' \
      | tail -8 \
      || true
  )"
  if [[ -n "$firebase_hint" ]]; then
    fail "app window never became key${exit_note} (Firebase/init crash likely) — log excerpt: ${firebase_hint} — full log: ${APP_LOG}, app report: ${APP_REPORT_COPY}"
  fi
  fail "app window never became key${exit_note} — see ${APP_LOG} and ${APP_REPORT_COPY}"
fi

if [[ "$PROBE_DYNAMIC_FIREBASE" == "1" ]]; then
  log "--- dynamic probe launch checks ---"
  rnfb_probe_launch_assert_framework_loaded
  # Retrospective scrape: distinguishes "never logged I-COR" from "log stream missed it".
  # --debug is required: I-COR000001 is debug-level (log show omits debug without it).
  # Written next to APP_LOG so the dynfb failure artifact can pick up *.retro.txt.
  RETRO_LOG="${APP_LOG}.retro.txt"
  xcrun simctl spawn "$UDID" log show --debug --style compact --last 2m \
    --predicate "process == \"${PROCESS_NAME}\" AND eventMessage CONTAINS \"I-COR\"" \
    >"$RETRO_LOG" 2>&1 || true
  log "retrospective log show (I-COR) → ${RETRO_LOG} ($(wc -l <"$RETRO_LOG" | tr -d ' ') lines)"
  rnfb_probe_launch_assert_configure_logged "$APP_LOG" "$APP_REPORT_COPY"
fi

xcrun simctl terminate "$UDID" "$BUNDLE_ID"
if [[ "$PROBE_DYNAMIC_FIREBASE" == "1" ]]; then
  log "PASS: iOS 27 sim launch smoke, dynamic probe (${pass_note}; RNFBFirebase.framework embedded and loaded, probe configure breadcrumb observed)"
else
  log "PASS: iOS 27 sim launch smoke (${pass_note}; no UIScene runtime issue)"
fi
