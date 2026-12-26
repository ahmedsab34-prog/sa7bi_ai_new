#!/usr/bin/env bash

set -Eeuo pipefail

DIAG="build/android-ui-smoke"
ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-5554}"
LOGCAT_PID=""
QEMU_MONITOR_PID=""

mkdir -p "${DIAG}"

capture_adb() {
  local output_file="$1"
  shift

  if timeout --signal=TERM --kill-after=2s 10s \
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

capture_host_diagnostics() {
  local label="$1"
  local report="${DIAG}/host-${label}.txt"

  echo "=== Capturing host diagnostics: ${label} ==="

  {
    echo "Timestamp:"
    date -u

    echo
    echo "=== Host identity ==="
    hostname
    uname -a

    echo
    echo "=== CPU information ==="
    getconf _NPROCESSORS_ONLN || true
    grep -m 1 "model name" /proc/cpuinfo || true

    echo
    echo "=== Memory ==="
    free -h || true
    grep -E "MemTotal|MemAvailable|SwapTotal|SwapFree" \
      /proc/meminfo || true

    echo
    echo "=== Disk ==="
    df -h || true

    echo
    echo "=== Emulator and ADB processes ==="
    ps -eo pid,ppid,stat,%cpu,%mem,etime,args \
      | grep -E "[e]mulator|[q]emu|[a]db" || true

    echo
    echo "=== Process limits ==="
    ulimit -a || true

    echo
    echo "=== KVM status ==="
    if [[ -e /dev/kvm ]]; then
      ls -l /dev/kvm || true
      test -r /dev/kvm \
        && echo "KVM readable: yes" \
        || echo "KVM readable: no"
      test -w /dev/kvm \
        && echo "KVM writable: yes" \
        || echo "KVM writable: no"
    else
      echo "/dev/kvm is missing."
    fi

    echo
    echo "=== ADB devices ==="
    timeout 10s adb devices -l || true

    echo
    echo "=== ADB server ==="
    timeout 10s adb server-status || true

    echo
    echo "=== Recent kernel messages ==="
    timeout 10s sudo dmesg -T 2>&1 \
      | tail -n 120 || true

  } > "${report}" 2>&1

  echo "Host diagnostics saved: ${report}"
}

start_qemu_monitor() {
  local report="${DIAG}/qemu-runtime-monitor.txt"

  (
    while true; do
      local pids
      pids="$(pgrep -f '[q]emu-system-x86_64-headless' || true)"

      {
        echo "Timestamp: $(date -u +%Y-%m-%dT%H:%M:%SZ)"

        if [[ -z "${pids}" ]]; then
          echo "QEMU_PROCESS_STATE=NOT_FOUND"
          break
        fi

        while IFS= read -r pid; do
          [[ -n "${pid}" && -r "/proc/${pid}/status" ]] || continue

          echo "QEMU_PID=${pid}"

          grep -E '^(Name|State|VmPeak|VmSize|VmRSS|Threads):' \
            "/proc/${pid}/status" || true

          echo "QEMU_STAT=$(cat "/proc/${pid}/stat" 2>/dev/null || true)"

          if [[ -r "/proc/${pid}/cgroup" ]]; then
            while IFS=: read -r hierarchy controllers group; do
              if [[ "${hierarchy}" == "0" ]]; then
                local cg="/sys/fs/cgroup${group}"

                for metric in memory.current memory.max memory.events; do
                  if [[ -r "${cg}/${metric}" ]]; then
                    echo "CGROUP_${metric}:"
                    cat "${cg}/${metric}"
                  fi
                done
              fi
            done < "/proc/${pid}/cgroup"
          fi
        done <<< "${pids}"

        echo "----------------------------------------"
      } >> "${report}" 2>&1

      sleep 2
    done
  ) &

  QEMU_MONITOR_PID=$!
  echo "${QEMU_MONITOR_PID}" > "${DIAG}/qemu-monitor-pid.txt"
}

capture_qemu_crash_artifacts() {
  local destination="${DIAG}/qemu-crash-artifacts"
  local database

  mkdir -p "${destination}"

  {
    echo "Timestamp:"
    date -u

    echo
    echo "=== Android runner temporary directory ==="
    find /tmp/android-runner -maxdepth 5 -type f \
      -printf '%p %s bytes\n' 2>&1 | head -n 300 || true

    echo
    echo "=== Recent host coredumps ==="

    if command -v coredumpctl >/dev/null 2>&1; then
      sudo coredumpctl --no-pager list \
        --since "15 minutes ago" 2>&1 | tail -n 100 || true
    else
      echo "coredumpctl is unavailable."
    fi

    echo
    echo "=== Kernel crash and OOM indicators ==="

    sudo dmesg -T 2>&1 \
      | grep -Ei 'qemu|emulator|oom|out of memory|killed process|segfault|general protection|kvm' \
      | tail -n 160 || true

  } > "${destination}/host-crash-index.txt" 2>&1

  for database in /tmp/android-runner/emu-crash-*.db; do
    [[ -d "${database}" ]] || continue

    mkdir -p "${destination}/$(basename "${database}")"

    find "${database}" -type f -size -25M -print0 2>/dev/null |
      while IFS= read -r -d '' file; do
        relative="${file#"${database}/"}"

        mkdir -p \
          "${destination}/$(basename "${database}")/$(dirname "${relative}")"

        cp -f "${file}" \
          "${destination}/$(basename "${database}")/${relative}" \
          2>/dev/null || true
      done
  done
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

wait_for_android_framework() {
  local attempt
  local boot_state
  local package_state
  local package_list
  local stable_checks=0
  local report="${DIAG}/android-framework-readiness.txt"

  echo "=== Checking Android framework readiness ==="

  for attempt in $(seq 1 30); do
    boot_state="$(
      timeout 5s adb -s "${ANDROID_SERIAL}" shell \
        getprop sys.boot_completed 2>/dev/null || true
    )"

    package_state="$(
      timeout 10s adb -s "${ANDROID_SERIAL}" shell \
        service check package 2>&1 || true
    )"

    package_list="$(
      timeout 15s adb -s "${ANDROID_SERIAL}" shell \
        cmd package list packages 2>&1 || true
    )"

    {
      echo "Attempt: ${attempt}"
      echo "Boot completed: ${boot_state}"
      echo "Package service: ${package_state}"
      echo "Package manager output:"
      echo "${package_list}"
      echo "------------------------------"
    } >> "${report}"

    if [[ "${boot_state}" == "1" ]] &&
       grep -q "Service package: found" <<< "${package_state}" &&
       grep -q "^package:" <<< "${package_list}"; then

      stable_checks=$((stable_checks + 1))
      echo "Android package services stable check: ${stable_checks}/3"

      if [[ "${stable_checks}" -ge 3 ]]; then
        echo "Android framework readiness verified."
        return 0
      fi
    else
      stable_checks=0
      echo "Android package services are not stable yet."
    fi

    sleep 5
  done

  echo "ERROR: Android package services did not stabilize."
  return 1
}

finish_diagnostics() {
  trap - EXIT
  set +e

  echo "=== Collecting bounded Android diagnostics ==="

  if [[ -n "${QEMU_MONITOR_PID}" ]] &&
     kill -0 "${QEMU_MONITOR_PID}" 2>/dev/null; then
    kill "${QEMU_MONITOR_PID}" 2>/dev/null
    wait "${QEMU_MONITOR_PID}" 2>/dev/null
  fi

  capture_host_diagnostics "final"
  capture_qemu_crash_artifacts

  if [[ -n "${LOGCAT_PID}" ]] &&
     kill -0 "${LOGCAT_PID}" 2>/dev/null; then
    kill "${LOGCAT_PID}" 2>/dev/null
    wait "${LOGCAT_PID}" 2>/dev/null
  fi

  capture_adb \
    "${DIAG}/adb-after-tests.txt" \
    devices -l

  capture_adb \
    "${DIAG}/package-service-after-tests.txt" \
    -s "${ANDROID_SERIAL}" shell service check package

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

capture_host_diagnostics "before-tests"
start_qemu_monitor

wait_for_emulator

capture_adb \
  "${DIAG}/adb-before-tests.txt" \
  devices -l

capture_adb \
  "${DIAG}/android-build-properties.txt" \
  -s "${ANDROID_SERIAL}" shell getprop ro.build.version.release

wait_for_android_framework

echo "=== Starting continuous Android logcat ==="

adb -s "${ANDROID_SERIAL}" logcat -b all -v threadtime \
  > "${DIAG}/android-logcat-live.txt" 2>&1 &

LOGCAT_PID=$!

echo "${LOGCAT_PID}" > "${DIAG}/logcat-pid.txt"

echo "=== START: Sa7bi AI navigation and retired HERO identity smoke test ==="
echo "Integration test timeout: 20 minutes"
echo "ADB reconnect retry limit: one attempt"
echo "Bluetooth isolation: disabled"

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
    echo "Collecting host diagnostics before reconnect."

    capture_host_diagnostics "adb-offline"

    echo "One bounded reconnect and retry will be attempted."

    adb reconnect offline >/dev/null 2>&1 || true

    if wait_for_emulator && wait_for_android_framework; then
      if run_navigation_test 2; then
        TEST_STATUS=0
      else
        TEST_STATUS=$?
      fi
    else
      echo "ERROR: Android services did not recover."
      TEST_STATUS=79
    fi

  elif grep -Fq "Broken pipe" "${FIRST_LOG}"; then
    echo "ERROR: Android package installation service failed."
    echo "No retry: this may indicate system_server failure."
    capture_host_diagnostics "package-service-failure"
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
