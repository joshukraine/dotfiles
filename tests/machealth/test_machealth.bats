#!/usr/bin/env bats

# Tests for machealth (see https://github.com/joshukraine/dotfiles/issues/275).
#
# The commands it reads are replaced with stubs on PATH, so results never depend
# on how busy the machine running the tests is.
#
# The load-bearing tests are the hung-probe ones. On a locked-up Mac, load looks
# low while ps never returns, and a health check that hangs with it is useless.

# Single quotes are deliberate: run_sourced expands that code in its own shell.
# shellcheck disable=SC2016

load '../helpers/common.bash'
load '../helpers/shell_helpers.bash'

setup() {
  MACHEALTH="${DOTFILES}/bin/.local/bin/machealth"
  require_file "${MACHEALTH}"

  TEST_TMPDIR="$(mktemp -d)"
  STUBS="${TEST_TMPDIR}/stubs"
  mkdir "${STUBS}"

  stub_sysctl "2.50" 1 65 "0.00M"
  stub_disk 200
  stub pmset 'echo "Note: No thermal warning level has been recorded"'
  stub ps 'echo " 12.5 204800 WindowServer"; echo "  3.0 512000 Google Chrome Helper (Renderer)"'
}

teardown() {
  if [ -n "${TEST_TMPDIR}" ] && [ -d "${TEST_TMPDIR}" ]; then
    rm -f "${STUBS:?}"/*
    rmdir "${STUBS}"
    rm -f "${TEST_TMPDIR:?}"/*
    rmdir "${TEST_TMPDIR}"
  fi
}

stub() { # NAME BODY
  printf '#!/bin/bash\n%s\n' "$2" >"${STUBS}/$1"
  chmod +x "${STUBS}/$1"
}

stub_sysctl() { # LOAD PRESSURE_LEVEL FREE_PERCENT SWAP_USED
  stub sysctl "cat <<'OUT'
hw.ncpu: 12
vm.loadavg: { $1 5.38 5.32 }
kern.memorystatus_vm_pressure_level: $2
kern.memorystatus_level: $3
vm.swapusage: total = 9216.00M  used = $4  free = 0.00M  (encrypted)
OUT"
}

stub_disk() { # FREE_GB
  stub df "echo 'Filesystem 1024-blocks Used Available Capacity Mounted on'
echo '/dev/disk3s1 971350180 1 $(($1 * 1048576)) 81% /System/Volumes/Data'"
}

run_machealth() {
  run env PATH="${STUBS}:${PATH}" "${MACHEALTH}" "$@"
}

# Source the script and run code against it, with a short probe timeout.
run_sourced() {
  run env PATH="${STUBS}:${PATH}" bash -c "source '${MACHEALTH}'; PROBE_TIMEOUT=1; $1"
}

assert_line_matches() { # PATTERN
  if ! grep -qE "$1" <<<"${output}"; then
    echo "No line matches: $1"
    echo "${output}"
    return 1
  fi
}

@test "a healthy Mac is OK throughout" {
  run_machealth
  [ "${status}" -eq 0 ]
  assert_line_matches '^Load +2\.50 5\.38 5\.32 \(12 cores\) +OK$'
  assert_line_matches '^Memory +65% free +OK$'
  assert_line_matches '^Swap +0 MB in use +OK$'
  assert_line_matches '^Disk +200 GB free +OK$'
  assert_line_matches '^Heat +no warnings +OK$'
  assert_line_matches '^Overall: OK$'
}

@test "process names keep their spaces" {
  run_machealth
  assert_line_matches '^500 MB +Google Chrome Helper \(Renderer\) +OK$'
}

@test "load is judged against the core count" {
  run_sourced 'for l in 12 12.1 48 48.1 749; do judge_load "$l" 12; done'
  [ "$(tr '\n' ' ' <<<"${output}")" = "OK BUSY BUSY ACT ACT " ]
}

@test "disk space is judged at 100 and 50 GB" {
  run_sourced 'for d in 101 100 50 49; do judge_disk "$d"; done'
  [ "$(tr '\n' ' ' <<<"${output}")" = "OK BUSY BUSY ACT " ]
}

@test "memory follows macOS's pressure level" {
  run_sourced 'for p in 1 2 4 0; do judge_memory "$p"; done'
  [ "$(tr '\n' ' ' <<<"${output}")" = "OK BUSY ACT UNKNOWN " ]
}

@test "large swap is BUSY but never ACT" {
  stub_sysctl "2.50" 1 65 "30000.00M"
  run_machealth
  assert_line_matches '^Swap +30000 MB in use +BUSY$'
}

@test "thermal readings are judged" {
  run_sourced 'echo "CPU_Speed_Limit = 100" | judge_heat; echo "CPU_Speed_Limit = 70" | judge_heat; echo "???" | judge_heat'
  [ "$(tr '\n' ' ' <<<"${output}")" = "OK BUSY UNKNOWN " ]
}

@test "a process filling one core is BUSY" {
  run_sourced 'for c in 89.9 90.0 99.4 100.0 114.0; do judge_proc_cpu "$c"; done'
  [ "$(tr '\n' ' ' <<<"${output}")" = "OK BUSY BUSY BUSY BUSY " ]
}

@test "a process above 4 GB is BUSY" {
  stub ps 'echo "114.0 7340032 bzserv"'
  run_machealth
  assert_line_matches '^114\.0% +bzserv +BUSY$'
  assert_line_matches '^7168 MB +bzserv +BUSY$'
}

@test "the overall verdict is the worst one" {
  stub_sysctl "20" 1 65 "0.00M"
  stub_disk 10
  run_machealth
  assert_line_matches '^Load .*BUSY$'
  assert_line_matches '^Overall: ACT$'
}

@test "a probe that fails is UNKNOWN, never OK" {
  stub df 'exit 1'
  run_machealth
  assert_line_matches '^Disk +could not be read +UNKNOWN$'
  assert_line_matches '^Overall: UNKNOWN$'
}

@test "a hung probe is ACT, and the rest still report" {
  stub ps 'exec sleep 30'
  SECONDS=0
  run_sourced 'main'
  [ "${status}" -eq 0 ]
  [ "${SECONDS}" -lt 10 ]
  assert_line_matches '^Processes +no answer in 1s +ACT$'
  assert_line_matches '^Load .*OK$'
  assert_line_matches '^Overall: ACT$'
}

# A process stuck inside the kernel survives SIGKILL. Ignoring kill -9 here
# reproduces that: the script must neither wait for it nor start another.
@test "an unkillable probe does not hang the script or pile up" {
  stub ps "echo started >>'${TEST_TMPDIR}/starts'; exec sleep 15"
  SECONDS=0
  run_sourced 'kill() { [[ "$1" == -9 ]] || builtin kill "$@"; }
    work="$(mktemp -d)"; trap cleanup EXIT
    run_probes; compact; run_probes; compact'
  [ "${status}" -eq 0 ]
  [ "${SECONDS}" -lt 10 ]
  [ "$(grep -c 'processes no answer ACT' <<<"${output}")" -eq 2 ]
  [ "$(wc -l <"${TEST_TMPDIR}/starts")" -eq 1 ]
}

@test "watch mode repeats one line per round" {
  PATH="${STUBS}:${PATH}" "${MACHEALTH}" -w 1 >"${TEST_TMPDIR}/watch" 3>&- &
  local pid=$!
  sleep 4
  kill "${pid}"
  wait "${pid}" || true
  [ "$(grep -cE '^[0-9:]{8} \| load 2\.50 .* OK$' "${TEST_TMPDIR}/watch")" -ge 2 ]
}

@test "bad arguments are refused" {
  run_machealth --nope
  [ "${status}" -eq 2 ]
  run_machealth -w 0
  [ "${status}" -eq 2 ]
  run_machealth -w soon
  [ "${status}" -eq 2 ]
}

@test "no temporary files are left behind" {
  mkdir "${TEST_TMPDIR}/t"
  run env TMPDIR="${TEST_TMPDIR}/t" PATH="${STUBS}:${PATH}" "${MACHEALTH}"
  rmdir "${TEST_TMPDIR}/t"
}
