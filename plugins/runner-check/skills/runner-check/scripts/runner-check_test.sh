#!/usr/bin/env bash
# Usage: runner-check_test.sh [script]. Every case gets its own folder. Cases that measure time run alone at the end.
# shellcheck disable=SC2016,SC2317,SC2329 # the fakes expand their variables themselves, cases are called by name
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
SCRIPT=${1:-$HERE/runner-check.sh}
ROOT=$(cd -P "$(mktemp -d)" && pwd)
trap 'rm -rf "$ROOT"' EXIT

# Only these tools are on the PATH, so a real docker, python3 or jq can never be called.
REAL_PLATFORM=$(uname -s)
case $REAL_PLATFORM in
  # ln -s copies there, and a copied bash.exe does not find its DLL.
  MINGW* | MSYS* | CYGWIN*) TOOLS=/usr/bin ;;
  *)
    TOOLS=$ROOT/tools
    mkdir "$TOOLS"
    for tool in awk bash cat chmod date du find grep hostname mkdir mv nice ps readlink rm rmdir sed sh sleep sort stat \
      tail tr xargs; do
      ln -s "$(command -v "$tool")" "$TOOLS/$tool"
    done
    ;;
esac

NEWLINE=$'\n'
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

skip() {
  echo "    $1"
  # shellcheck disable=SC2086
  [ -z "$LIVE_PIDS" ] || kill $LIVE_PIDS 2>/dev/null
  exit $SKIPPED
}

given_platform() {
  fake uname "echo $1"
  case $1 in
    MINGW* | MSYS* | CYGWIN*) SCRATCH=$CLAUDE_CODE_TMPDIR/claude/s ;;
    *) SCRATCH=$CLAUDE_CODE_TMPDIR/claude-$UID/s ;;
  esac
  mkdir -p "$SCRATCH"
}

# given_device <path> <name>: what df calls the device of exactly this path, "hang" for one that does not answer
given_device() { echo "$1|$2" >>"$D/devices"; }

# given_docker <what "docker system df" does> [address of the host] [data folder]
given_docker_that() {
  mkdir -p "$D/docker"
  echo "${2:-unix:///var/run/docker.sock}" >"$D/docker.host"
  echo "${3:-$D/docker}" >"$D/docker.root"
  echo '[[Backing Filesystem extfs]]' >"$D/docker.driver"
  echo /run/containerd/containerd.sock >"$D/docker.containerd"
  fake docker 'case $1 in
  context) exec cat "$D/docker.host" ;;
  info)
    case $3 in
      *DriverStatus*) exec cat "$D/docker.driver" ;;
      *Containerd*) exec cat "$D/docker.containerd" ;;
      *) exec cat "$D/docker.root" ;;
    esac
    ;;
esac
echo call >>"$D/docker.calls"
'"$1"
}

# given_docker [address of the host] [data folder]
given_docker() {
  given_docker_that '
printf "Images\t117GB\t33.5GB (28%%)\nLocal Volumes\t512MB\t0B (0%%)\nBuild Cache\t2kB\t2kB\n"' "$@"
}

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

# Starts a real process. Sets LIVE, LIVE_START and LIVE_DOMAIN as Claude Code writes them, and OTHER_START.
live_process() {
  local shell waited=0
  sleep 60 &
  LIVE=$!
  LIVE_PIDS="$LIVE_PIDS $LIVE"
  case $REAL_PLATFORM in
    Linux)
      LIVE_START=$(sed 's/.*) //' "/proc/$LIVE/stat" | cut -d ' ' -f 20)
      LIVE_DOMAIN="linux:$(cat /etc/machine-id 2>/dev/null):$(readlink /proc/self/ns/pid)"
      OTHER_START=$((LIVE_START - 1))
      ;;
    Darwin)
      LIVE_START=$(LC_ALL=C TZ=UTC ps -o lstart= -p "$LIVE")
      LIVE_DOMAIN=darwin
      OTHER_START='Tue Dec 29 09:39:59 2020'
      ;;
    MINGW* | MSYS* | CYGWIN*)
      shell=$(command -v powershell.exe) || skip 'no PowerShell for the start time'
      # The Windows PID changes when the forked bash becomes sleep.
      until [[ $(cat "/proc/$LIVE/exename" 2>/dev/null) == *sleep* ]]; do
        [ $waited -lt 50 ] || skip 'no Windows PID for the test process'
        sleep 0.1
        waited=$((waited + 1))
      done
      LIVE=$(cat "/proc/$LIVE/winpid")
      LIVE_START=$("$shell" -NoProfile -NonInteractive -Command \
        "(Get-Process -Id $LIVE).StartTime.ToFileTimeUtc()" </dev/null | tr -d '\r')
      LIVE_DOMAIN=$(PATH=$TOOLS hostname 2>/dev/null | tr -d '\r')
      LIVE_DOMAIN=${LIVE_DOMAIN:+win32:$LIVE_DOMAIN}
      OTHER_START=$((LIVE_START - 100000000))
      fake powershell.exe "exec \"$shell\" \"\$@\""
      ;;
    *) skip "no start time known for $REAL_PLATFORM" ;;
  esac
}

# given_macos_ps <start in UTC> <start in local time>, for PID 4242
given_macos_ps() {
  given_platform Darwin
  echo "$1" >"$D/utc"
  echo "$2" >"$D/local-time"
  fake ps 'for pid in "$@"; do :; done
[ "$pid" = 4242 ] || kill -0 "$pid" 2>/dev/null || exit 1
case "$*" in *lstart*) if [ "${TZ-}" = UTC ]; then cat "$D/utc"; else cat "$D/local-time"; fi ;; esac'
}

run() { OUT=$(PATH=$BIN:$TOOLS bash "$SCRIPT" "$@" 2>&1 </dev/null); }

context_is_json() {
  if [ "$JSON_PARSER" = jq ]; then
    printf '%s' "$OUT" | jq -e .hookSpecificOutput.additionalContext >/dev/null || fail "no valid JSON: $OUT"
  elif [ -n "$JSON_PARSER" ]; then
    printf '%s' "$OUT" | "$JSON_PARSER" -c 'import json, sys
json.loads(sys.stdin.buffer.read().decode("utf-8"))["hookSpecificOutput"]["additionalContext"]' 2>/dev/null ||
      fail "no valid JSON: $OUT"
  fi
}

USED='Scratchpads, von laufenden Sessions benutzt oder genannt'
ENDED='Scratchpads beendeter Sessions'
UNCLEAR='Scratchpads, Session unklar'

# --- Sessions ---------------------------------------------------------------

test_running_session() {
  live_process
  given_session "$LIVE" s1 "$LIVE_START" "$LIVE_DOMAIN"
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
  live_process
  given_session "$LIVE" s1 "$OTHER_START"
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$ENDED"
  lacks "$USED"
}

test_start_time_missing() {
  live_process
  given_session "$LIVE" s1 ''
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$UNCLEAR"
  lacks "$ENDED"
}

test_other_pid_namespace() {
  given_session 999999999 s1 5 'linux:acme:pid:[1]'
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$UNCLEAR"
  lacks "$ENDED"
}

foreign_domain_is_unclear() {
  given_session 999999999 s1 5 "$1"
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$UNCLEAR"
  lacks "$ENDED"
}

test_macos_session_seen_from_linux() {
  given_platform Linux
  foreign_domain_is_unclear darwin
}

test_windows_session_seen_from_macos() {
  given_macos_ps '' ''
  foreign_domain_is_unclear win32:acme-pc
}

test_unknown_domain() { foreign_domain_is_unclear acme:1; }

test_no_owner() {
  given_transcript s1 - $OWN
  given_scratchpad $OWN
  given_scratchpad $OTHER
  run report --fresh
  has "$UNCLEAR: 4 MB, 2 Ordner"
  lacks "$ENDED"
}

test_number_in_foreign_running_transcript() {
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
  given_macos_ps 'Tue Dec 29 09:39:59 2026 ' 'Tue Dec 29 10:39:59 2026 '
  mkdir -p "$HOME/Library/Developer/CoreSimulator/Devices"
  given_session 4242 s1 'Tue Dec 29 09:39:59 2026' darwin
  given_session 999999999 s2 'any format' darwin
  given_transcript s1 $OWN
  given_transcript s2 $OTHER
  given_scratchpad $OWN
  given_scratchpad $OTHER
  run report --fresh
  has "$USED: 2 MB, 1 Ordner"
  has "$ENDED: 2 MB, 1 Ordner"
  has 'Simulatoren: 0 MB'
}

# macos_start_is <expected label> <procStart> [UTC start] [local start]
macos_start_is() {
  given_macos_ps "${3:-Tue Dec 29 09:39:59 2026}" "${4:-Tue Dec 29 10:39:59 2026}"
  given_session 4242 s1 "$2" darwin
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$1: 2 MB, 1 Ordner"
}

test_macos_start_in_utc() { macos_start_is "$USED" 'Tue Dec 29 09:39:59 2026 '; }

test_macos_start_in_local_time() { macos_start_is "$USED" 'Tue Dec 29 10:39:59 2026'; }

test_macos_start_differs() { macos_start_is "$ENDED" 'Tue Dec 29 09:39:58 2026'; }

test_macos_start_in_unknown_format() { macos_start_is "$UNCLEAR" '2026-12-29T09:39:59Z'; }

test_macos_ps_in_unknown_format() { macos_start_is "$UNCLEAR" 'Tue Dec 29 09:39:59 2026' '29 Dez 2026'; }

test_macos_start_on_single_digit_day() {
  macos_start_is "$USED" 'Tue Jan 5 09:39:59 2027' 'Tue Jan  5 09:39:59 2027 ' 'Tue Jan  5 10:39:59 2027 '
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
  export LOCALAPPDATA='C:\acme\local'
  fake cygpath 'case $2 in "C:"*) printf "%s\n" "$D/local" ;; *) printf "%s\n" "$2" ;; esac'
  SCRATCH=$D/local/Temp/claude/s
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
  has "Temp: 6 MB ($D/local/Temp)"
  lacks 'C:'
}

test_windows_computer_name() {
  given_windows
  fake hostname 'echo ACME-PC'
  given_session 7007 s3 134110000000000000 win32:acme-pc
  given_session 7008 s1 134110000000000000 win32:other-pc
  rm "$HOME/.claude/sessions/5005.json"
  run report --fresh
  has "- 2 MB $THIRD"
  lacks "- 2 MB $OWN"
}

test_windows_without_computer_name() {
  given_windows
  fake hostname 'exit 1'
  given_session 7007 s3 134110000000000000 win32:
  run report --fresh
  lacks "$ENDED"
}

test_windows_same_drive() {
  given_windows
  given_device "$HOME" C:
  given_device "$SCRATCH" 'C:/Users/acme user/AppData/Local/Temp'
  given_device "$D/local/Temp" D:
  run report --fresh
  has "$ENDED: 2 MB, 1 Ordner ($SCRATCH)"
  has 'Temp: 6 MB, liegt auf einem anderen Dateisystem'
}

test_windows_network_path() {
  given_windows
  given_device "$HOME" C:
  given_device "$SCRATCH" //C/share
  run report --fresh
  has "$ENDED: 2 MB, 1 Ordner, liegt auf einem anderen Dateisystem"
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
  ! grep -q '^$' "$CACHE/state" || fail 'empty lines in the state'
}

test_docker_on_other_disk() {
  given_platform Linux
  given_docker unix:///var/run/docker.sock "$D/docker"
  given_device "$D/docker" /dev/other
  run report --fresh
  has 'Docker-Images: 116 GB, davon 33 GB laut Docker unbenutzt, liegt auf einem anderen Dateisystem'
}

# given_containerd_store <folder of containerd>
given_containerd_store() {
  given_platform Linux
  given_docker
  echo '[[driver-type io.containerd.snapshotter.v1]]' >"$D/docker.driver"
  # Stands in for the configuration of containerd.
  fake sed "echo '$1'"
}

test_containerd_store_on_other_disk() {
  mkdir "$D/containerd"
  given_containerd_store "$D/containerd"
  given_device "$D/containerd" /dev/other
  run report --fresh
  has 'Docker-Images: 116 GB, davon 33 GB laut Docker unbenutzt, liegt auf einem anderen Dateisystem'
  has 'Docker-Build-Cache: 0 MB, davon 0 MB laut Docker unbenutzt, liegt auf einem anderen Dateisystem'
  has "Docker-Volumes: 512 MB, davon 0 MB laut Docker unbenutzt$NEWLINE"
}

test_containerd_store_not_visible() {
  given_containerd_store "$D/missing"
  run report --fresh
  has 'Docker-Images: 116 GB, davon 33 GB laut Docker unbenutzt, Ort unbekannt, nicht zu dieser Platte gezaehlt'
  has "Docker-Volumes: 512 MB, davon 0 MB laut Docker unbenutzt$NEWLINE"
}

test_containerd_of_unknown_folder() {
  mkdir "$D/containerd"
  given_containerd_store "$D/containerd"
  echo /var/run/docker/containerd/containerd.sock >"$D/docker.containerd"
  run report --fresh
  has 'Docker-Images: 116 GB, davon 33 GB laut Docker unbenutzt, Ort unbekannt'
}

test_remote_docker() {
  given_docker ssh://acme@example.com
  run report --fresh
  has 'unbenutzt, Docker-Host ueber Netzwerk, nicht zu dieser Platte gezaehlt'
  lacks 'anderen Dateisystem'
}

test_docker_folder_not_visible() {
  given_platform Linux
  given_docker unix:///var/run/docker.sock "$D/missing"
  run report --fresh
  has 'unbenutzt, Ort unbekannt, nicht zu dieser Platte gezaehlt'
  lacks 'anderen Dateisystem'
}

test_docker_in_local_vm() {
  given_macos_ps '' ''
  given_docker unix:///var/run/docker.sock "$D/missing"
  run report --fresh
  has 'Docker-Images: 116 GB'
  lacks 'nicht zu dieser Platte'
}

test_docker_not_answering() {
  given_docker_that 'echo "Cannot connect" >&2; exit 1'
  run report --fresh
  has 'Docker: nicht gemessen, Docker antwortet nicht'
}

test_hanging_docker_hits_limit() {
  export RUNNER_CHECK_TIMEOUT_SECONDS=1
  given_docker_that 'sleep 50'
  local start=$SECONDS
  run report --fresh
  has 'Docker: nicht gemessen, Zeitgrenze 1 s'
  lacks 'Docker: 0'
  [ $((SECONDS - start)) -lt 15 ] || fail "took $((SECONDS - start)) s"
}

test_hook_returns_while_docker_hangs() {
  export RUNNER_CHECK_TIMEOUT_SECONDS=3
  given_docker_that 'sleep 50'
  local start=$SECONDS waited=0
  run hook
  [ $((SECONDS - start)) -le 2 ] || fail "hook took $((SECONDS - start)) s"
  has 'die Messung laeuft im Hintergrund'
  while [ ! -e "$CACHE/state" ] && [ $waited -lt 60 ]; do
    sleep 0.5
    waited=$((waited + 1))
  done
  run report
  has 'Docker: nicht gemessen, Zeitgrenze 3 s'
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
  given_device "$SCRATCH" tmpfs
  run report --fresh
  has "$ENDED: 2 MB, 1 Ordner, liegt auf einem anderen Dateisystem"
}

test_macos_volumes_of_one_container() {
  given_macos_ps '' ''
  mkdir "$D/extra"
  export RUNNER_CHECK_EXTRA_DIRS=$D/extra
  given_transcript s1 $OWN
  given_scratchpad $OWN
  given_device "$HOME" /dev/disk3s5
  given_device "$SCRATCH" /dev/disk3s1s1
  given_device "$D/extra" /dev/disk31s5
  run report --fresh
  has "$ENDED: 2 MB, 1 Ordner ($SCRATCH)"
  has 'Zusatzordner: 0 MB, liegt auf einem anderen Dateisystem'
}

test_zfs_datasets_of_one_pool() {
  given_platform Linux
  fake stat 'echo zfs'
  given_transcript s1 $OWN
  given_scratchpad $OWN
  given_device "$HOME" tank/home
  given_device "$SCRATCH" tank/tmp
  run report --fresh
  has "$ENDED: 2 MB, 1 Ordner ($SCRATCH)"
}

test_nfs_is_no_zfs_pool() {
  given_platform Linux
  fake stat 'echo nfs'
  given_transcript s1 $OWN
  given_scratchpad $OWN
  given_device "$HOME" server:/home
  given_device "$SCRATCH" server:/tmp
  run report --fresh
  has "$ENDED: 2 MB, 1 Ordner, liegt auf einem anderen Dateisystem"
}

test_hanging_network_drive() {
  export RUNNER_CHECK_TIMEOUT_SECONDS=1
  mkdir "$D/share"
  export RUNNER_CHECK_EXTRA_DIRS=$D/share
  given_device "$D/share" hang
  run report --fresh
  has "Zusatzordner: nicht gemessen, Zeitgrenze 1 s, nicht zu dieser Platte gezaehlt ($D/share)"
}

test_hanging_config_folder() {
  export RUNNER_CHECK_TIMEOUT_SECONDS=1
  mkdir -p "$D/share/sessions"
  export RUNNER_CHECK_CONFIG_DIRS=$D/share
  given_device "$D/share/sessions" hang
  given_transcript s1 $OWN
  given_scratchpad $OWN
  run report --fresh
  has "$UNCLEAR"
  has 'nicht vollstaendig lesbar'
  lacks "$ENDED"
}

# A limit on the file size stands in for a full disk: small files fit, the list of the folders does not.
test_full_disk_keeps_last_state() {
  (ulimit -f 8 && ! head -c 100000 /dev/zero >"$D/probe") 2>/dev/null ||
    skip 'no limit on the file size on this system'
  local number
  # seq of macOS prints such numbers as 1e+11.
  for ((number = 100000000001; number <= 100000000200; number++)); do mkdir "$SCRATCH/$number"; done
  given_state 7200 "item\t9000000\tdisk\tCache\t/acme\t-"
  (
    ulimit -f 8
    PATH=$BIN:$TOOLS exec bash "$SCRIPT" measure </dev/null >/dev/null 2>&1
  )
  run report
  has 'Stand vor 2 h'
  has '- Cache: 9,2 GB (/acme)'
  lacks Scratchpads
}

test_full_disk_ends_the_wait_for_the_lock() {
  # XFSZ is ignored, so that writing fails as on a full disk instead of ending the process.
  (trap '' XFSZ && ulimit -f 0 && ! echo x >"$D/probe") 2>/dev/null || skip 'no limit on the file size on this system'
  local waited=0
  {
    trap '' XFSZ
    ulimit -f 0
    PATH=$BIN:$TOOLS bash "$SCRIPT" report --fresh 2>&1 </dev/null
    echo finished
  } | cat >"$D/out" &
  while ! grep -q '^finished' "$D/out" && [ $waited -lt 60 ]; do
    sleep 0.2
    waited=$((waited + 1))
  done
  OUT=$(cat "$D/out")
  rm -rf "$CACHE"
  has 'Frische Messung nicht moeglich'
}

test_growth() {
  given_state 7200 "item\t1000000\tdisk\tDocker-Images\t-\t-"
  mv "$CACHE/state" "$CACHE/state.previous"
  given_state 0 "item\t6000000\tdisk\tDocker-Images\t-\t-" "item\t9000000\tdisk\tCache\t/acme\t-"
  run hook
  has 'groesster Posten Cache: 9,2 GB'
  has 'Am staerksten gewachsen: Docker-Images: 6,1 GB, +5,1 GB in 2 h'
}

test_unassigned_rest() {
  given_free 200
  given_state 60 "item\t300000000\tdisk\tCache\t/acme\t-" "item\t400000000\tother\tCache\t/other\t-" \
    "item\t100000000\tdisk\tDocker-VM, enthaelt die Docker-Posten\t/vm\t-" \
    "item\t150000000\tdisk\tDocker-Images\t-\t-" "item\t50000000\tdisk\tDocker-Volumes\t-\t-"
  run report
  has 'Nicht zugeordnet: etwa 307 GB der belegten 819 GB (Schaetzung'
  has 'andere Benutzerkonten fehlen'
  has RUNNER_CHECK_EXTRA_DIRS
  run hook
  has 'Nicht zugeordnet: etwa 307 GB'
  context_is_json
}

test_unassigned_rest_with_docker_only_in_vm() {
  given_free 200
  given_state 60 "item\t500000000\tdisk\tDocker-VM, enthaelt die Docker-Posten\t/vm\t-" \
    "item\t?\tdisk\tDocker\t-\tDocker antwortet nicht"
  run report
  has 'Nicht zugeordnet: etwa 307 GB der belegten 819 GB (Schaetzung'
}

test_unassigned_rest_with_unmeasured_item() {
  given_state 60 "item\t?\tdisk\tDocker\t-\tZeitgrenze 1 s"
  run report
  has 'der belegten 512 GB, samt den nicht gemessenen Posten'
}

test_unmeasured_item_of_unknown_place() {
  given_free 200
  given_state 60 "item\t?\tunknown\tDocker\t-\tDocker antwortet nicht, Ort unbekannt" \
    "item\t90000000\tunknown\tZusatzordner\t/share\tOrt unbekannt"
  run hook
  has '- Docker: nicht gemessen, Docker antwortet nicht'
  has 'samt den nicht gemessenen Posten'
  lacks '- Zusatzordner'
}

test_no_rest_when_small_or_negative() {
  given_free 200
  given_state 60 "item\t790000000\tdisk\tCache\t/acme\t-"
  run report
  lacks 'Nicht zugeordnet'
  given_state 60 "item\t900000000\tdisk\tCache\t/acme\t-"
  run report
  lacks 'Nicht zugeordnet'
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
  local name='a "b" \c ü' shown='/a \"b\" \\c ü/.claude/projects'
  case $REAL_PLATFORM in
    # A backslash separates folders there.
    MINGW* | MSYS* | CYGWIN*) name='a "b" ü' shown='/a \"b\" ü/.claude/projects' ;;
  esac
  export HOME="$D/$name"
  mkdir -p "$HOME/.claude/sessions" "$HOME/.claude/projects"
  given_free 100
  run report --fresh
  run hook
  has "$shown"
  context_is_json
}

measure_together() {
  given_docker_that 'sleep 1'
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
  sleep 60 &
  LIVE_PIDS=$!
  echo "$LIVE_PIDS $(date +%s)" >"$CACHE/lock"
  run measure
  [ -e "$CACHE/state" ] || fail 'no state'
}

test_orphaned_lock_with_own_pid() {
  # exec keeps the PID, so the script finds its own one in the lock.
  PATH=$BIN:$TOOLS bash -c 'echo $$ >"$1" && exec bash "$2" measure' sh "$CACHE/lock" "$SCRIPT" </dev/null
  [ -e "$CACHE/state" ] || fail 'no state'
}

test_lock_older_than_a_day() {
  live_measurement
  echo "$LIVE" >"$CACHE/lock"
  touch -t 202001010000 "$CACHE/lock"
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

# A process with the name of the script, as a measurement that is still running.
live_measurement() {
  echo 'while :; do sleep 0.2; done' >"$D/${SCRIPT##*/}"
  bash "$D/${SCRIPT##*/}" measure &
  LIVE=$!
  LIVE_PIDS="$LIVE_PIDS $LIVE"
}

test_live_lock() {
  live_measurement
  echo "$LIVE $(($(date +%s) - 90000))" >"$CACHE/lock"
  run measure
  [ ! -e "$CACHE/state" ] || fail 'measured in spite of the lock'
}

test_cleanup_spares_files_of_living_processes() {
  live_measurement
  : >"$CACHE/work.$LIVE"
  : >"$CACHE/work.999999999"
  run measure
  [ -e "$CACHE/state" ] || fail 'no state'
  [ -e "$CACHE/work.$LIVE" ] || fail 'removed the file of a living process'
  [ ! -e "$CACHE/work.999999999" ] || fail 'left the file of a dead process'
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
  local waited=0
  while [ ! -e "$D/docker.calls" ] && [ $waited -lt 100 ]; do
    sleep 0.1
    waited=$((waited + 1))
  done
  [ -e "$D/docker.calls" ] || fail 'did not measure'
}

# --- Runner -----------------------------------------------------------------

run_case() {
  FAILED=0 LIVE_PIDS=''
  D=$ROOT/$1
  export D
  BIN=$D/bin HOME=$D/home CLAUDE_CODE_TMPDIR=$D/tmp
  CACHE=$HOME/.cache/runner-check
  mkdir -p "$BIN" "$HOME/.claude/sessions" "$HOME/.claude/projects/acme-shop" "$CACHE"
  export HOME CLAUDE_CODE_TMPDIR
  unset XDG_CACHE_HOME CLAUDE_CONFIG_DIR LOCALAPPDATA "${!RUNNER_CHECK_@}"
  given_free 500
  given_platform "$REAL_PLATFORM"
  fake df 'read -r free <"$D/free"
device="/dev/acme disk"
[ ! -e "$D/devices" ] || while IFS="|" read -r path name; do
  [ "$2" != "$path" ] || device=$name
done <"$D/devices"
[ "$device" != hang ] || sleep 50
echo "Filesystem 1024-blocks Used Available Capacity Mounted on"
echo "$device 1000000000 1 ${free}000000 1% /acme disk"'
  "$1"
  # shellcheck disable=SC2086
  [ -z "$LIVE_PIDS" ] || kill $LIVE_PIDS 2>/dev/null
  exit $FAILED
}

# Under Windows python3 may be a placeholder that only opens the store.
JSON_PARSER=''
if python3 -c '' 2>/dev/null; then JSON_PARSER=python3; elif command -v jq >/dev/null; then JSON_PARSER=jq; fi

SKIPPED=77
ALONE='test_fresh_state_starts_nothing test_hanging_docker_hits_limit test_hook_returns_while_docker_hangs'
cpus=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo "${NUMBER_OF_PROCESSORS:-4}")
passed=0 failures=0 skips=0
started=$SECONDS

report_case() {
  case $2 in
    0) echo "ok   $1" && passed=$((passed + 1)) ;;
    "$SKIPPED") echo "skip $1" && skips=$((skips + 1)) ;;
    *) echo "FAIL $1" && failures=$((failures + 1)) ;;
  esac
  cat "$ROOT/$1.log"
}

cases=()
for case in $(declare -F | sed -n 's/^declare -f \(test_.*\)/\1/p'); do
  case " $ALONE " in *" $case "*) continue ;; esac
  while [ "$(jobs -pr | wc -l)" -ge "$cpus" ]; do sleep 0.05; done
  # Bash 3.2 forgets the exit status of older background jobs, so it goes into a file.
  {
    (run_case "$case")
    echo $? >"$ROOT/$case.status"
  } >"$ROOT/$case.log" 2>&1 &
  cases[${#cases[@]}]=$case
done
wait
for case in "${cases[@]}"; do report_case "$case" "$(cat "$ROOT/$case.status")"; done
for case in $ALONE; do
  (run_case "$case") >"$ROOT/$case.log" 2>&1
  report_case "$case" $?
done
[ -n "$JSON_PARSER" ] || echo 'skip JSON syntax check in all cases: neither python3 nor jq'
echo "$passed ok, $failures failed, $skips skipped, $((SECONDS - started)) s"
[ $failures = 0 ]
