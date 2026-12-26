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
    5s \
    adb "$@" > "${output_file}" 2>&1; then
    return 0
  else
    local status=$?
    {
      echo
      echo "ADB command unavailable or timed out."
      echo "Exit status: ${status}"
      echo "Command: adb $*"
    } >> "${output_file}"
    return 0
  fi
}

wait_for_emulator() {
  local attempt
  local state

  for attempt in $(seq 1 60); do
    state="$(
      timeout 5s adb -s "${ANDROID_SERIAL}" get-state 2>/dev/null \
        || true
    )"

    if [[ "${state}" == "device" ]]; then
      echo "Android emulator is online."
      return 0
    fi

    if [[ "${state}" == "offline" ]]; then
      echo "Emulator is offline; requesting ADB reconnect."
      adb reconnect offline >/dev/null 2>&1 || true
    fi

    sleep 2
  done

  echo "ERROR: Emulator did not become online."
  return 1
}

disable_emulator_bluetooth() {
  echo "=== Isolating Bluetooth on CI emulator ==="

  capture_adb \
    "${DIAG}/bluetooth-before.txt" \
    -s "${ANDROID_SERIAL}" shell dumpsys bluetooth_manager

  if timeout \
    --signal=TERM \
    --kill-after=2s \
    10s \
    adb -s "${ANDROID_SERIAL}" shell svc bluetooth disable \
    > "${DIAG}/bluetooth-disable-command.txt" 2>&1; then
    echo "Bluetooth disable command completed."
  else
    echo "WARNING: Bluetooth disable command did not complete."
  fi

  sleep 5

  capture_adb \
    "${DIAG}/bluetooth-setting-after.txt" \
    -s "${ANDROID_SERIAL}" shell settings get global bluetooth_on

  capture_adb \
    "${DIAG}/bluetooth-after.txt" \
    -s "${ANDROID_SERIAL}" shell dumpsys bluetooth_manager

  echo "Bluetooth isolation diagnostics saved."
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

  echo "=== Diagnostics collection finished ==="
}

run_navigation_test() {
  local attempt="$1"
  local log_file="${DIAG}/flutter-test-navigation-attempt-${attempt}.txt"
  local status=0

  echo "=== Navigation smoke test attempt ${attempt} ==="

  set +e

  timeout \
    --signal=TERM \
    --kill-after=15s \
    20m \
    bash -o pipefail -c '
      flutter test \
        integration_test/sa7bi_app_smoke_test.dart \
        --no-pub \
        -d "${ANDROID_SERIAL}" \
        --reporter expanded
    ' 2>&1 | tee "${log_file}"

  status=${PIPESTATUS[0]}

  set -e

  return "${status}"
}

trap finish_diagnostics EXIT

echo "=== Emulator startup ==="

wait_for_emulator

capture_adb \
  "${DIAG}/adb-before-tests.txt" \
  devices -l

capture_adb \
  "${DIAG}/android-build-properties.txt" \
  -s "${ANDROID_SERIAL}" shell getprop ro.build.version.release

disable_emulator_bluetooth

echo "=== Starting continuous Android logcat ==="

adb -s "${ANDROID_SERIAL}" logcat -b all -v threadtime \
  > "${DIAG}/android-logcat-live.txt" 2>&1 &

LOGCAT_PID=$!

echo "${LOGCAT_PID}" > "${DIAG}/logcat-pid.txt"

echo "=== START: Sa7bi AI navigation and retired HERO identity smoke test ==="
echo "Integration test timeout: 20 minutes"
echo "ADB offline retry limit: one attempt"

TEST_STATUS=0

if run_navigation_test 1; then
  TEST_STATUS=0
else
  TEST_STATUS=$?
fi

if [[ "${TEST_STATUS}" -ne 0 ]]; then
  FIRST_LOG="${DIAG}/flutter-test-navigation-attempt-1.txt"

  ADB_STATE="$(
    timeout 5s adb -s "${ANDROID_SERIAL}" get-state 2>/dev/null \
      || true
  )"

  if grep -Fq "adb: device offline" "${FIRST_LOG}" ||
     [[ "${ADB_STATE}" == "offline" ]]; then

    echo "Detected explicit ADB offline failure."
    echo "One bounded reconnect and retry will be attempted."

    adb reconnect offline >/dev/null 2>&1 || true

    if wait_for_emulator; then
      if run_navigation_test 2; then
        TEST_STATUS=0
      else
        TEST_STATUS=$?
      fi
    else
      echo "ERROR: Emulator did not recover after the single reconnect."
      TEST_STATUS=79
    fi
  else
    echo "No ADB offline condition detected."
    echo "Not retrying a possible application or assertion failure."
  fi
fi

{
  if [[ "${TEST_STATUS}" -eq 0 ]]; then
    echo "PASS: Navigation and Khalasana identity smoke test."
  else
    echo "FAIL: Navigation and Khalasana identity smoke test."
    echo "Exit status: ${TEST_STATUS}"

    if [[ "${TEST_STATUS}" -eq 124 ]]; then
      echo "Reason: Integration test exceeded the 20-minute timeout."
    fi
  fi
} | tee "${DIAG}/test-summary.txt"

echo "${TEST_STATUS}" > "${DIAG}/exit-status.txt"

if [[ "${TEST_STATUS}" -ne 0 ]]; then
  exit "${TEST_STATUS}"
fi

echo "Android navigation and Khalasana identity smoke test passed."
