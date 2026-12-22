
#!/usr/bin/env bash

set -Eeuo pipefail

DIAG="build/android-ui-smoke"
ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-5554}"
LOGCAT_PID=""

mkdir -p "${DIAG}"

capture_adb() {
  local output_file="$1"
  shift

  if timeout \
    --signal=TERM \
    --kill-after=2s \
    8s \
    adb "$@" > "${output_file}" 2>&1; then
    return 0
  else
    local status=$?
    {
      echo
      echo "ADB diagnostic command failed or timed out."
      echo "Exit status: ${status}"
      echo "Command: adb $*"
    } >> "${output_file}"
    return 0
  fi
}

finish_diagnostics() {
  trap - EXIT
  set +e

  echo "=== Collecting bounded Android diagnostics ==="

  if [[ -n "${LOGCAT_PID}" ]] &&
     kill -0 "${LOGCAT_PID}" 2>/dev/null; then
    kill "${LOGCAT_PID}" 2>/dev/null
    wait "${LOGCAT_PID}" 2>/dev/null
  fi

  capture_adb \
    "${DIAG}/adb-after-tests.txt" \
    devices -l

  capture_adb \
    "${DIAG}/android-logcat-final.txt" \
    logcat -d -b all -v threadtime

  capture_adb \
    "${DIAG}/memory-after-tests.txt" \
    shell dumpsys meminfo

  capture_adb \
    "${DIAG}/processes-after-tests.txt" \
    shell dumpsys activity processes

  echo "=== Diagnostics collection finished ==="
}

trap finish_diagnostics EXIT

echo "=== Emulator startup ==="

if ! timeout \
  --signal=TERM \
  --kill-after=5s \
  90s \
  adb -s "${ANDROID_SERIAL}" wait-for-device; then
  echo "ERROR: Android emulator did not become available."
  exit 1
fi

capture_adb \
  "${DIAG}/adb-before-tests.txt" \
  devices -l

capture_adb \
  "${DIAG}/android-getprop.txt" \
  -s "${ANDROID_SERIAL}" shell getprop

capture_adb \
  "${DIAG}/memory-before-tests.txt" \
  -s "${ANDROID_SERIAL}" shell dumpsys meminfo

echo "=== Starting continuous Android logcat ==="

adb -s "${ANDROID_SERIAL}" logcat -b all -v threadtime \
  > "${DIAG}/android-logcat-live.txt" 2>&1 &

LOGCAT_PID=$!

echo "${LOGCAT_PID}" > "${DIAG}/logcat-pid.txt"

echo "=== START: Sa7bi AI navigation and official HERO identity smoke test ==="

TEST_STATUS=0

set +e

timeout \
  --signal=TERM \
  --kill-after=15s \
  12m \
  flutter test \
    integration_test/sa7bi_app_smoke_test.dart \
    --no-pub \
    -d "${ANDROID_SERIAL}" \
    --reporter expanded \
    2>&1 | tee "${DIAG}/flutter-test-navigation.txt"

TEST_STATUS=${PIPESTATUS[0]}

set -e

if [[ "${TEST_STATUS}" -eq 0 ]]; then
  echo "PASS: Navigation and HERO identity smoke test." \
    | tee "${DIAG}/test-summary.txt"
else
  {
    echo "FAIL: Navigation and HERO identity smoke test."
    echo "Exit status: ${TEST_STATUS}"
  } | tee "${DIAG}/test-summary.txt"
fi

echo "Navigation and HERO identity test exit: ${TEST_STATUS}" \
  > "${DIAG}/exit-status.txt"

if [[ "${TEST_STATUS}" -ne 0 ]]; then
  exit "${TEST_STATUS}"
fi

echo "Android navigation and official HERO identity smoke test passed."
