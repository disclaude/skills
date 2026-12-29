#!/usr/bin/env bash
# Usage: runner-check_test.sh [script]. Every case gets its own folder and runs in parallel.
# shellcheck disable=SC2016,SC2317,SC2329 # the fakes expand their variables themselves, cases are called by name
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
SCRIPT=${1:-$HERE/runner-check.sh}
ROOT=$(cd -P "$(mktemp -d)" && pwd)
trap 'rm -rf "$ROOT"' EXIT

# Only these tools are on the PATH, so a real docker, python3 or jq can never be called.
TOOLS=$ROOT/tools
mkdir "$TOOLS"
for tool in awk bash cat chmod date du find grep mkdir mv nice readlink rm rmdir sh sleep sort tail tr xargs; do
  ln -s "$(command -v "$tool")" "$TOOLS/$tool"
done

OWN=111111111111
OTHER=222222222222
THIRD=333333333333

# --- Helpers ----------------------------------------------------------------

fail() {
  echo "    $1"
  FAILED=1
}

has() { case $OUT in *"$1"*) ;; *) fail "missing: $1 | in: $OUT" ;; esac; }

lacks() { case $OUT in *"$1"*) fail "unexpected: $1 | in: $OUT" ;; esac; }

fake() {
  printf '#!/bin/sh\n%s\n' "$2" >"$BIN/$1"
  chmod +x "$BIN/$1"
}

# given_free <GB> of 1000 GB, in units of 10^6 KB
given_free() { echo "$1" >"$D/free"; }

given_platform() { fake uname "echo $1"; }

given_docker() {
  fake docker 'echo call >>"$D/docker.calls"
printf "Images\t117GB\t33.5GB (28%%)\nLocal Volumes\t512MB\t0B (0%%)\nBuild Cache\t2kB\t2kB\n"'
}

given_slow_docker() { fake docker "echo call >>\"\$D/docker.calls\"; sleep $1"; }

# given_session <pid> <id> <procStart> [pidDomain]
given_session() {
  local domain=${4:+,\"pidDomain\":\"$4\"}
  echo "{\"pid\":$1,\"sessionId\":\"$2\",\"cwd\":\"/acme/shop\",\"procStart\":\"$3\"$domain}" \
    >"$HOME/.claude/sessions/$1.json"
}

# given_transcript <id> <own number or -> [named number...]
given_transcript() {
  local file=$HOME/.claude/projects/acme-shop/$1.jsonl number
  [ "$2" = - ] || echo "{\"scratchpadDirectory\":\"$SCRATCH/$2/scratchpad\"}" >>"$file"
  shift 2
  echo '{"text":"hello"}' >>"$file"
  for number in "$@"; do echo "{\"text\":\"look at $SCRATCH/$number/scratchpad\"}" >>"$file"; done
}

given_scratchpad() {
  mkdir -p "$SCRATCH/$1/scratchpad"
  head -c 2000000 /dev/zero >"$SCRATCH/$1/scratchpad/file"
}

given_history() { echo "$(($(date +%s) - $1)) $(($2 * 1000000))" >>"$CACHE/disk"; }

# given_state <age in seconds> [line...]
given_state() {
  echo "runner-check 1 $(($(date +%s) - $1)) 3" >"$CACHE/state"
  shift
  [ $# = 0 ] || printf '%b\n' "$@" >>"$CACHE/state"
  echo end >>"$CACHE/state"
}

live_process() {
  sleep 60 &
  LIVE=$!
  LIVE_PIDS="$LIVE_PIDS $LIVE"
  LIVE_START=''
  [ ! -r "/proc/$LIVE/stat" ] || LIVE_START=$(sed 's/.*) //' "/proc/$LIVE/stat" | cut -d ' ' -f 20)
}

run() { OUT=$(PATH=$BIN:$TOOLS bash "$SCRIPT" "$@" 2>&1 </dev/null); }

context_is_json() {
  # The strict check needs a parser, which the machine may not have.
  if [ -n "$PYTHON" ]; then
    printf '%s' "$OUT" | "$PYTHON" -c 'import json, sys
json.loads(sys.stdin.buffer.read().decode("utf-8"))["hookSpecificOutput"]["additionalContext"]' 2>/dev/null ||
      fail "no valid JSON: $OUT"
  fi
}

needs_proc() { [ -r /proc/self/stat ] || { echo '    skipped, no /proc'; exit 0; }; }

USED='Scratchpads, von laufenden Sessions benutzt oder genannt'
ENDED='Scratchpads beendeter Sessions'
UNCLEAR='Scratchpads, Session unklar'

# --- Sessions ---------------------------------------------------------------

test_running_session() {
  needs_proc
  live_process
  given_session "$LIVE" s1 "$LIVE_START" "linux:$(cat /etc/machine-id 2>/dev/null):$(readlink /proc/self/ns/pid)"
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$USED"
  lacks "$ENDED"
}

test_ended_session() {
  given_session 999999999 s1 5
  given_transcript s1 $OWN
  given_transcript s2 $OTHER
  given_scratchpad $OWN
  given_scratchpad $OTHER
  run report --fresh
  has "$ENDED: 4 MB, 2 Ordner"
  has "- 2 MB $OWN"
  lacks "$SCRATCH/$OWN"
  lacks "$USED"
}

test_reused_pid() {
  needs_proc
  live_process
  given_session "$LIVE" s1 "$((LIVE_START - 1))"
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$ENDED"
  lacks "$USED"
}

test_start_time_missing() {
  needs_proc
  live_process
  given_session "$LIVE" s1 ''
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$UNCLEAR"
  lacks "$ENDED"
}

test_other_pid_namespace() {
  needs_proc
  given_session 999999999 s1 5 'linux:acme:pid:[1]'
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$UNCLEAR"
  lacks "$ENDED"
}

test_no_owner() {
  given_transcript s1 - $OWN
  given_scratchpad $OWN
  given_scratchpad $OTHER
  run report --fresh
  has "$UNCLEAR: 4 MB, 2 Ordner"
  lacks "$ENDED"
}

test_number_in_foreign_running_transcript() {
  needs_proc
  live_process
  given_session "$LIVE" s1 "$LIVE_START"
  given_transcript s1 $OWN $OTHER
  given_transcript s2 $OTHER
  given_transcript s3 $THIRD
  for number in $OWN $OTHER $THIRD; do given_scratchpad "$number"; done
  run report --fresh
  has "$USED: 4 MB, 2 Ordner"
  has "$ENDED: 2 MB, 1 Ordner"
}

test_number_in_subagent_of_running_session() {
  needs_proc
  live_process
  given_session "$LIVE" s1 "$LIVE_START"
  given_transcript s1 $OWN
  given_transcript s2 $OTHER
  given_scratchpad $OTHER
  mkdir -p "$HOME/.claude/projects/acme-shop/s1/subagents"
  echo "{\"text\":\"$SCRATCH/$OTHER/scratchpad\"}" >"$HOME/.claude/projects/acme-shop/s1/subagents/a.jsonl"
  run report --fresh
  has "$USED"
  lacks "$ENDED"
}

test_unreadable_session_file() {
  echo '{"broken' >"$HOME/.claude/sessions/7.json"
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$UNCLEAR"
  has 'gilt kein Scratchpad als beendet'
  lacks "$ENDED"
}

test_session_in_sibling_config_folder() {
  needs_proc
  live_process
  mkdir -p "$HOME/.claude-acme/sessions"
  ln -s "$HOME/.claude/projects" "$HOME/.claude-acme/projects"
  given_session "$LIVE" s1 "$LIVE_START"
  mv "$HOME/.claude/sessions/$LIVE.json" "$HOME/.claude-acme/sessions/"
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$USED"
  lacks "$ENDED"
}

test_macos() {
  given_platform Darwin
  fake ps 'kill -0 "$2"'
  mkdir -p "$HOME/Library/Developer/CoreSimulator/Devices"
  live_process
  given_session "$LIVE" s1 'any format'
  given_session 999999999 s2 'any format'
  given_transcript s1 $OWN
  given_transcript s2 $OTHER
  given_scratchpad $OWN
  given_scratchpad $OTHER
  run report --fresh
  has "$USED: 2 MB, 1 Ordner"
  has "$ENDED: 2 MB, 1 Ordner"
  has 'Devices: 0 MB'
}

test_macos_without_working_ps() {
  given_platform Darwin
  fake ps 'exit 1'
  given_session 999999999 s1 'any format'
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$UNCLEAR"
  lacks "$ENDED"
}

given_windows() {
  given_platform MINGW64_NT-10.0
  export LOCALAPPDATA=$D/local
  SCRATCH=$LOCALAPPDATA/Temp/claude/s
  unset CLAUDE_CODE_TMPDIR
  fake ps '[ "$1" = -W ] || exit 1
echo "      PID    PPID    PGID     WINPID   TTY         UID    STIME COMMAND"
echo "     1001       1    1001       4004  ?         197609 10:00:00 /usr/bin/bash"
echo "I    1002       1    1002       5005  ?         197609 10:00:00 claude.exe"
echo "     1003       1    1003       6006  ?         197609 10:00:00 claude.exe"'
  given_session 5005 s1 134110000000000000
  given_session 6006 s2 134110000000000000
  given_session 7007 s3 134110000000000000
  local id number
  for id in 1 2 3; do
    number=$id$id$id$id$id$id$id$id$id$id$id$id
    given_scratchpad $number
    printf '{"scratchpadDirectory":"C:\\\\Temp\\\\claude\\\\s\\\\%s\\\\scratchpad"}\n' "$number" \
      >"$HOME/.claude/projects/acme-shop/s$id.jsonl"
  done
}

test_windows() {
  given_windows
  fake powershell.exe 'printf "5005 134110000000000000\r\n6006 134119999999999999\r\n"'
  run report --fresh
  has "$USED: 2 MB, 1 Ordner"
  has "$ENDED: 4 MB, 2 Ordner"
}

test_windows_without_powershell() {
  given_windows
  run report --fresh
  has "$UNCLEAR: 4 MB, 2 Ordner"
  has "$ENDED: 2 MB, 1 Ordner"
}

# --- Items ------------------------------------------------------------------

test_no_docker() {
  run report --fresh
  lacks Docker
  has 'Transkripte: 0 MB'
}

test_docker() {
  given_docker
  run report --fresh
  has 'Docker-Images: 116 GB, davon 33 GB laut Docker unbenutzt'
  has 'Docker-Volumes: 512 MB'
  has 'Docker-Build-Cache: 0 MB'
}

test_docker_not_answering() {
  fake docker 'echo "Cannot connect" >&2; exit 1'
  run report --fresh
  has 'Docker: nicht gemessen, Docker antwortet nicht'
}

test_hanging_docker_hits_limit() {
  export RUNNER_CHECK_TIMEOUT_SECONDS=1
  given_slow_docker 50
  local start=$SECONDS
  run report --fresh
  has 'Docker: nicht gemessen, Zeitgrenze 1 s'
  lacks 'Docker: 0'
  [ $((SECONDS - start)) -lt 15 ] || fail "took $((SECONDS - start)) s"
}

test_hook_returns_while_docker_hangs() {
  export RUNNER_CHECK_TIMEOUT_SECONDS=4
  given_slow_docker 50
  local start=$SECONDS waited=0
  run hook
  [ $((SECONDS - start)) -le 2 ] || fail "hook took $((SECONDS - start)) s"
  has 'die Messung laeuft im Hintergrund'
  while [ ! -e "$CACHE/state" ] && [ $waited -lt 30 ]; do
    sleep 0.5
    waited=$((waited + 1))
  done
  run report
  has 'Docker: nicht gemessen, Zeitgrenze 4 s'
}

test_extra_folder_with_spaces_and_exclusion() {
  mkdir -p "$HOME/acme shop/data" "$HOME/skip me"
  head -c 3000000 /dev/zero >"$HOME/acme shop/data/file"
  # shellcheck disable=SC2088 # the script expands the tilde
  export RUNNER_CHECK_EXTRA_DIRS="~/acme shop;$HOME/skip me;$HOME/missing"
  export RUNNER_CHECK_EXCLUDE='/nothing;*/skip *'
  run report --fresh
  has "Zusatzordner: 3 MB ($HOME/acme shop)"
  has "Zusatzordner: nicht gemessen, Ordner fehlt ($HOME/missing)"
  lacks 'skip me'
}

test_other_file_system() {
  given_transcript s1 $OWN
  given_scratchpad $OWN
  echo "$SCRATCH" >"$D/other"
  run report --fresh
  has "$ENDED: 2 MB, 1 Ordner, liegt auf einem anderen Dateisystem"
}

test_growth() {
  given_state 7200 "item\t1000000\tdisk\tDocker-Images\t-\t-"
  mv "$CACHE/state" "$CACHE/state.previous"
  given_state 0 "item\t6000000\tdisk\tDocker-Images\t-\t-" "item\t9000000\tdisk\tCache\t/acme\t-"
  run hook
  has 'groesster Posten Cache: 9,2 GB'
  has 'Am staerksten gewachsen: Docker-Images: 6,1 GB, +5,1 GB in 2 h'
}

# --- Free space -------------------------------------------------------------

test_first_run() {
  given_free 500
  run hook
  has 'runner-check: 512 GB frei von 1024 GB (50 % belegt), erste Messung.'
  lacks WARNUNG
  context_is_json
}

test_just_below_limit() {
  given_free 201
  run hook
  has '(79 % belegt)'
  lacks WARNUNG
}

test_at_limit() {
  given_free 200
  given_state 60 "item\t9000000\tdisk\tCache\t/acme\t-" "item\t?\tdisk\tDocker\t-\tZeitgrenze 1 s" \
    "item\t99000000\tother\tScratchpads beendeter Sessions\t/tmp\t3 Ordner"
  run hook
  has '(80 % belegt)'
  has 'WARNUNG'
  has 'Grenzwert 80 % erreicht'
  has 'ohne sein ausdrueckliches Ja'
  has '- Cache: 9,2 GB (/acme)'
  has '- Docker: nicht gemessen, Zeitgrenze 1 s'
  has 'Reste: Scratchpads beendeter Sessions: 101 GB'
  lacks '- Scratchpads'
  context_is_json
}

test_change_since_last_measurement() {
  given_free 500
  given_history 90000 900
  given_history 3700 504
  run hook
  has '4,0 GB weniger in 1 h'
  lacks WARNUNG
}

test_forecast_warns() {
  given_free 400
  given_history 7200 440
  run hook
  has WARNUNG
  has 'beim gemessenen Tempo in etwa 20 h voll'
}

test_forecast_ignores_short_distance() {
  given_free 400
  given_history 600 440
  run hook
  has '40 GB weniger in 10 min'
  lacks WARNUNG
}

test_df_fails() {
  fake df 'exit 1'
  run hook
  has 'Der freie Platz liess sich nicht messen'
  context_is_json
}

# --- Settings, cache, lock --------------------------------------------------

test_invalid_settings() {
  export RUNNER_CHECK_LIMIT_PERCENT='viel"' RUNNER_CHECK_MAX_AGE_MINUTES=0
  given_free 200
  run hook
  has WARNUNG
  has 'RUNNER_CHECK_LIMIT_PERCENT=\"viel\"\" ist ungueltig'
  context_is_json
  run report
  has 'RUNNER_CHECK_LIMIT_PERCENT="viel"" ist ungueltig (erlaubt 1 bis 99), es gilt die Vorgabe 80.'
  has 'RUNNER_CHECK_MAX_AGE_MINUTES="0" ist ungueltig'
}

test_limit_setting() {
  export RUNNER_CHECK_LIMIT_PERCENT=090
  given_free 150
  run hook
  lacks WARNUNG
  given_free 90
  run hook
  has 'Grenzwert 90 % erreicht'
}

test_damaged_cache() {
  printf 'runner-check 1 17\0garbage\nitem\tx' >"$CACHE/state"
  printf 'garbage\n08 5\n%s 500000000\n' "$(($(date +%s) - 7200))" >"$CACHE/disk"
  given_free 500
  run hook
  has 'unveraendert seit 2 h'
  has 'Hintergrundstand ist beschaedigt'
  has 'Verlauf des freien Platzes war beschaedigt'
  context_is_json
  run report --fresh
  has 'Transkripte: 0 MB'
  lacks beschaedigt
}

test_cache_not_writable() {
  rm -rf "$HOME/.cache"
  : >"$HOME/.cache"
  given_free 500
  run hook
  has '(50 % belegt)'
  has 'ist nicht beschreibbar'
  context_is_json
}

test_special_characters() {
  export HOME="$D/a \"b\" \\c ü"
  mkdir -p "$HOME/.claude/sessions" "$HOME/.claude/projects"
  given_free 100
  run report --fresh
  run hook
  has '/a \"b\" \\c ü/.claude/projects'
  context_is_json
}

measure_together() {
  fake docker 'echo call >>"$D/docker.calls"; sleep 1'
  local pids=''
  for _ in 1 2 3 4 5 6; do
    PATH=$BIN:$TOOLS bash "$SCRIPT" measure </dev/null >/dev/null 2>&1 &
    pids="$pids $!"
  done
  # shellcheck disable=SC2086
  wait $pids
  OUT=$(cat "$D/docker.calls")
  [ "$OUT" = call ] || fail "measured more or less than once: $OUT"
  [ -e "$CACHE/state" ] || fail 'no state'
  [ ! -e "$CACHE/lock" ] || fail 'lock left behind'
}

test_parallel_starts() { measure_together; }

test_parallel_starts_with_orphaned_lock() {
  echo "999999999 $(date +%s)" >"$CACHE/lock"
  measure_together
  run report
  has 'Die vorige Hintergrundmessung brach ab'
}

test_orphaned_lock_of_reused_pid() {
  echo "$$ $(($(date +%s) - 8000))" >"$CACHE/lock"
  run measure
  [ -e "$CACHE/state" ] || fail 'no state'
}

test_orphaned_empty_lock() {
  : >"$CACHE/lock"
  run measure
  [ ! -e "$CACHE/state" ] || fail 'took over a new lock'
  touch -t 202001010000 "$CACHE/lock"
  run measure
  [ -e "$CACHE/state" ] || fail 'no state'
}

test_live_lock() {
  echo "$$ $(date +%s)" >"$CACHE/lock"
  run measure
  [ ! -e "$CACHE/state" ] || fail 'measured in spite of the lock'
}

test_fresh_state_starts_nothing() {
  given_docker
  given_state 3500
  run hook
  sleep 1
  [ ! -e "$D/docker.calls" ] || fail 'measured again'
  lacks fresh
  given_state 3700
  run hook
  sleep 1
  [ -e "$D/docker.calls" ] || fail 'did not measure'
}

# --- Runner -----------------------------------------------------------------

run_case() {
  FAILED=0 LIVE_PIDS=''
  D=$ROOT/$1
  export D
  BIN=$D/bin HOME=$D/home CLAUDE_CODE_TMPDIR=$D/tmp
  CACHE=$HOME/.cache/runner-check
  SCRATCH=$CLAUDE_CODE_TMPDIR/claude-$UID/s
  mkdir -p "$BIN" "$HOME/.claude/sessions" "$HOME/.claude/projects/acme-shop" "$CACHE" "$SCRATCH"
  export HOME CLAUDE_CODE_TMPDIR
  unset XDG_CACHE_HOME CLAUDE_CONFIG_DIR LOCALAPPDATA "${!RUNNER_CHECK_@}"
  given_free 500
  given_platform "$REAL_PLATFORM"
  fake df 'read -r free <"$D/free"
device="/dev/acme disk"
other=
[ ! -e "$D/other" ] || read -r other <"$D/other"
[ "$2" != "$other" ] || device=tmpfs
echo "Filesystem 1024-blocks Used Available Capacity Mounted on"
echo "$device 1000000000 1 ${free}000000 1% /acme disk"'
  "$1"
  # shellcheck disable=SC2086
  [ -z "$LIVE_PIDS" ] || kill $LIVE_PIDS 2>/dev/null
  exit $FAILED
}

REAL_PLATFORM=$(uname -s)
PYTHON=$(command -v python3 || true)
cases=$(declare -F | sed -n 's/^declare -f \(test_.*\)/\1/p')
started=$SECONDS
pids=()
for case in $cases; do
  (run_case "$case") >"$ROOT/$case.log" 2>&1 &
  pids[${#pids[@]}]=$!
done
failures=0 index=0
for case in $cases; do
  if wait "${pids[$index]}"; then echo "ok   $case"; else
    echo "FAIL $case"
    failures=$((failures + 1))
  fi
  cat "$ROOT/$case.log"
  index=$((index + 1))
done
echo "$index cases, $failures failed, $((SECONDS - started)) s"
[ $failures = 0 ]
