#!/usr/bin/env bash

set -uo pipefail

DIAG="build/android-ui-smoke"
mkdir -p "${DIAG}"

LOGCAT_PID=""

echo "=== Emulator startup ==="

adb wait-for-device
adb devices -l > "${DIAG}/adb-before-tests.txt" 2>&1 || true
adb shell getprop > "${DIAG}/android-getprop.txt" 2>&1 || true
adb shell dumpsys meminfo > "${DIAG}/memory-before-tests.txt" 2>&1 || true

echo "=== Starting continuous Android logcat ==="

adb logcat -b all -v threadtime \
  > "${DIAG}/android-logcat-live.txt" 2>&1 &
LOGCAT_PID=$!

echo "${LOGCAT_PID}" > "${DIAG}/logcat-pid.txt"

finish_diagnostics() {
  echo "=== Collecting final emulator diagnostics ==="

  adb devices -l > "${DIAG}/adb-after-tests.txt" 2>&1 || true

  adb logcat -d -b all -v threadtime \
    > "${DIAG}/android-logcat-final.txt" 2>&1 || true

  adb shell dumpsys meminfo \
    > "${DIAG}/memory-after-tests.txt" 2>&1 || true

  adb shell dumpsys activity processes \
    > "${DIAG}/processes-after-tests.txt" 2>&1 || true

  if [[ -n "${LOGCAT_PID}" ]] && kill -0 "${LOGCAT_PID}" 2>/dev/null; then
    kill "${LOGCAT_PID}" 2>/dev/null || true
    wait "${LOGCAT_PID}" 2>/dev/null || true
  fi
}

trap finish_diagnostics EXIT

TEST_NAME="Sa7bi AI navigation and official HERO identity smoke test"
OUTPUT_FILE="flutter-test-navigation.txt"

echo "=== START: ${TEST_NAME} ==="

TEST_STATUS=0

if flutter test \
  integration_test/sa7bi_app_smoke_test.dart \
  --no-pub \
  -d emulator-5554 \
  --reporter expanded \
  --plain-name "${TEST_NAME}" \
  2>&1 | tee "${DIAG}/${OUTPUT_FILE}"; then

  echo "PASS: ${TEST_NAME}" | tee -a "${DIAG}/test-summary.txt"
else
  TEST_STATUS=$?

  echo "FAIL: ${TEST_NAME} (exit ${TEST_STATUS})" \
    | tee -a "${DIAG}/test-summary.txt"
fi

echo "Navigation and HERO identity test exit: ${TEST_STATUS}" \
  > "${DIAG}/exit-status.txt"

if [[ "${TEST_STATUS}" -ne 0 ]]; then
  exit "${TEST_STATUS}"
fi

echo "Android navigation and official HERO identity smoke test passed."
