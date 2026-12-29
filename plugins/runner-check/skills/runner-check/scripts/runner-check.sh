#!/usr/bin/env bash
# Reports disk space, what grows and what ended sessions left behind. Writes only to its own cache folder.
# Runs with Bash 3.2 and with BSD, GNU, BusyBox and Git Bash tools.
#
#   runner-check.sh hook             SessionStart hook: JSON with a short context, starts "measure" if needed
#   runner-check.sh report           full report from the last background measurement
#   runner-check.sh report --fresh   measure now, wait for it, then report
#   runner-check.sh measure          background measurement, started by the hook
set -u
export LC_ALL=C
umask 077

LIMIT_PERCENT=80
MAX_AGE_MINUTES=60
TIMEOUT_SECONDS=180
MIN_GAP_SECONDS=3600
WARN_SECONDS=86400
LOCK_MAX_SECONDS=7200
FRESH_WAIT_SECONDS=900
MIN_CHANGE_KB=97657  # 0,1 GB
MIN_GROWTH_KB=976562 # 1 GB
MIN_REST_PERCENT=10
TOP_ITEMS=5
TOP_FOLDERS=10
HISTORY_LINES=500

DOCKER_VM='Docker-VM, enthaelt die Docker-Posten'
TAB=$'\t'
NL=$'\n'
SELF=${BASH_SOURCE[0]}
NOTES=''

note() { NOTES="$NOTES$1$NL"; }

now() { NOW=$(date +%s); }

# --- Settings ---------------------------------------------------------------

# number_setting <variable> <target> <min> <max>
number_setting() {
  local value=${!1-} default=${!2}
  [ -n "$value" ] || return 0
  if [[ $value =~ ^[0-9]{1,6}$ ]] && [ $((10#$value)) -ge "$3" ] && [ $((10#$value)) -le "$4" ]; then
    printf -v "$2" '%s' $((10#$value))
  else
    note "Einstellung $1=\"$value\" ist ungueltig (erlaubt $3 bis $4), es gilt die Vorgabe $default."
  fi
}

init() {
  number_setting RUNNER_CHECK_LIMIT_PERCENT LIMIT_PERCENT 1 99
  number_setting RUNNER_CHECK_MAX_AGE_MINUTES MAX_AGE_MINUTES 1 100000
  number_setting RUNNER_CHECK_TIMEOUT_SECONDS TIMEOUT_SECONDS 1 3600
  case $(uname -s) in
    Linux) PLATFORM=linux ;;
    Darwin) PLATFORM=macos ;;
    MINGW* | MSYS* | CYGWIN*) PLATFORM=windows ;;
    *) PLATFORM=other ;;
  esac
  CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/runner-check
  STATE=$CACHE/state
  PREVIOUS=$CACHE/state.previous
  HISTORY=$CACHE/disk
  LOCK=$CACHE/lock
  if ! mkdir -p "$CACHE" 2>/dev/null || [ ! -w "$CACHE" ]; then
    note "Cache-Ordner $CACHE ist nicht beschreibbar, Verlauf und Posten fehlen."
  fi
  now
}

# split_list <value>: entries separated by ";" into LIST, a leading ~/ becomes the home folder
split_list() {
  local entry old_ifs=$IFS
  LIST=()
  set -f
  IFS=';'
  for entry in $1; do
    # shellcheck disable=SC2088 # the literal tilde of the setting is meant
    case $entry in '~/'*) entry=$HOME/${entry#??} ;; esac
    [ -z "$entry" ] || LIST[${#LIST[@]}]=$entry
  done
  IFS=$old_ifs
  set +f
}

excluded() {
  local glob
  split_list "${RUNNER_CHECK_EXCLUDE-}"
  for glob in ${LIST[@]+"${LIST[@]}"}; do
    # shellcheck disable=SC2254 # the setting holds globs
    case $1 in $glob) return 0 ;; esac
  done
  return 1
}

# --- Text -------------------------------------------------------------------

# Decimal units like Docker and Finder, result in SIZE.
size() {
  local tenths=$(($1 * 1024 / 100000000))
  if [ "$tenths" -ge 100 ]; then
    SIZE="$((tenths / 10)) GB"
  elif [ "$tenths" -ge 10 ]; then
    SIZE="$((tenths / 10)),$((tenths % 10)) GB"
  else
    SIZE="$(($1 * 1024 / 1000000)) MB"
  fi
}

span() {
  local seconds=$1
  [ "$seconds" -ge 0 ] || seconds=0
  if [ "$seconds" -lt 3600 ]; then
    SPAN="$((seconds / 60)) min"
  elif [ "$seconds" -lt 172800 ]; then
    SPAN="$((seconds / 3600)) h"
  else
    SPAN="$((seconds / 86400)) Tagen"
  fi
}

json_text() {
  local s=$1
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//$'\n'/\\n}
  s=${s//$'\t'/ }
  s=${s//[[:cntrl:]]/}
  JSON=$s
}

# --- Free space -------------------------------------------------------------

# df_of <path>: sets DF_DEVICE, DF_TOTAL and DF_FREE in KB. Device names may contain spaces.
df_of() {
  local line pattern='^(.*[^ ]) +([0-9]+) +([0-9]+) +([0-9]+) +[0-9]+%'
  line=$(df -Pk "$1" 2>/dev/null)
  line=${line##*"$NL"}
  [[ $line =~ $pattern ]] || return 1
  DF_DEVICE=${BASH_REMATCH[1]} DF_TOTAL=${BASH_REMATCH[2]} DF_FREE=${BASH_REMATCH[4]}
  [ "$DF_TOTAL" -gt 0 ]
}

# Sets TOTAL, FREE, CHANGE (text), ALARM (reason or empty). "record" as argument adds to the history.
check_disk() {
  local time free base_time='' base_free='' elapsed drop bad=0 lines=0
  CHANGE='' ALARM=''
  df_of "$HOME" || return 1
  TOTAL=$DF_TOTAL FREE=$DF_FREE
  # "Used" of df leaves out the other volumes of an APFS container, so count what is not free.
  PERCENT=$(((TOTAL - FREE) * 100 / TOTAL))
  [ "$PERCENT" -lt "$LIMIT_PERCENT" ] || ALARM="Grenzwert $LIMIT_PERCENT % erreicht"

  if [ -r "$HISTORY" ]; then
    while read -r time free || [ -n "$time" ]; do
      lines=$((lines + 1))
      if ! [[ $time =~ ^[1-9][0-9]{0,11}$ && $free =~ ^(0|[1-9][0-9]{0,14})$ ]]; then
        bad=1
      elif [ -z "$base_time" ] || [ $((NOW - time)) -ge $MIN_GAP_SECONDS ]; then
        [ "$time" -gt "$NOW" ] || base_time=$time base_free=$free
      fi
    done <"$HISTORY"
    [ $bad = 0 ] || note 'Der Verlauf des freien Platzes war beschaedigt, unlesbare Zeilen zaehlen nicht.'
  fi

  if [ -n "$base_time" ]; then
    elapsed=$((NOW - base_time)) drop=$((base_free - FREE))
    span $elapsed
    if [ $((drop < 0 ? -drop : drop)) -lt $MIN_CHANGE_KB ]; then
      CHANGE="unveraendert seit $SPAN"
    elif [ $drop -gt 0 ]; then
      size $drop
      CHANGE="$SIZE weniger in $SPAN"
    else
      size $((-drop))
      CHANGE="$SIZE mehr in $SPAN"
    fi
    if [ $drop -ge $MIN_CHANGE_KB ] && [ $elapsed -ge $MIN_GAP_SECONDS ] &&
      [ $((FREE * elapsed)) -lt $((drop * WARN_SECONDS)) ]; then
      span $((FREE * elapsed / drop))
      ALARM="${ALARM:+$ALARM, }beim gemessenen Tempo in etwa $SPAN voll"
    fi
  else
    CHANGE='erste Messung'
  fi

  [ "${1-}" = record ] || return 0
  { echo "$NOW $FREE" >>"$HISTORY"; } 2>/dev/null || return 0
  if [ $bad = 1 ] || [ $lines -ge $((HISTORY_LINES * 2)) ]; then
    grep -E '^[1-9][0-9]* [0-9]+$' "$HISTORY" | tail -n $HISTORY_LINES >"$HISTORY.$$" &&
      mv -f "$HISTORY.$$" "$HISTORY"
  fi
}

# --- State file -------------------------------------------------------------

# state_time <file>: sets STATE_TIME and STATE_SECONDS, fails for a missing or damaged file
state_time() {
  local first pattern='^runner-check 1 ([1-9][0-9]{0,11}) ([0-9]{1,6})$'
  [ -r "$1" ] || return 1
  read -r first <"$1" || return 1
  [[ $first =~ $pattern ]] || return 1
  STATE_TIME=${BASH_REMATCH[1]} STATE_SECONDS=${BASH_REMATCH[2]}
  awk -F '\t' '
    $1 == "item" && (NF != 6 || $2 !~ /^([0-9]+|\?)$/) { bad = 1 }
    $1 == "folder" && (NF != 3 || $2 !~ /^[0-9]+$/) { bad = 1 }
    { last = $1 }
    END { exit bad || last != "end" }' "$1"
}

# Sets STATE_AGE in seconds, empty without a usable state.
load_state() {
  STATE_AGE='' GROWTH_SPAN='' ROWS=''
  if ! state_time "$STATE"; then
    [ ! -e "$STATE" ] || note 'Der letzte Hintergrundstand ist beschaedigt und wird neu gemessen.'
    return 0
  fi
  local kind text time=$STATE_TIME seconds=$STATE_SECONDS previous=/dev/null
  if state_time "$PREVIOUS" && [ "$STATE_TIME" -lt "$time" ]; then
    previous=$PREVIOUS
    span $((time - STATE_TIME))
    GROWTH_SPAN=$SPAN
  fi
  STATE_TIME=$time STATE_SECONDS=$seconds STATE_AGE=$((NOW - time))
  # Columns: size, growth, "disk" or "other", name, path, remark
  ROWS=$(awk -F '\t' -v OFS='\t' '
    $1 != "item" { next }
    FILENAME != ARGV[2] { before[$4 FS $5] = $2; next }
    {
      old = before[$4 FS $5]
      print $2, (old ~ /^[0-9]+$/ && $2 != "?" ? $2 - old : "-"), $3, $4, $5, $6
    }' "$previous" "$STATE" | sort -t "$TAB" -k1,1nr)
  while IFS=$TAB read -r kind text; do
    [ "$kind" != note ] || note "$text"
  done <"$STATE"
}

state_is_old() {
  [ -z "$STATE_AGE" ] || [ "$STATE_AGE" -lt 0 ] || [ "$STATE_AGE" -ge $((MAX_AGE_MINUTES * 60)) ]
}

# row_text <size> <growth> <where> <name> <path> <remark>: sets ROW
row_text() {
  if [ "$1" = '?' ]; then
    ROW="$4: nicht gemessen"
  else
    size "$1"
    ROW="$4: $SIZE"
  fi
  [ "$6" = - ] || ROW="$ROW, $6"
  if [ "$2" != - ] && [ "$2" -ge $MIN_CHANGE_KB ]; then
    size "$2"
    ROW="$ROW, +$SIZE in $GROWTH_SPAN"
  fi
  [ "$3" = disk ] || ROW="$ROW, liegt auf einem anderen Dateisystem"
  [ "$5" = - ] || ROW="$ROW ($5)"
}

# --- Measurement ------------------------------------------------------------

# limited <command...>: output in $WORK, exit 124 after TIMEOUT_SECONDS. macOS has no timeout command.
limited() {
  local pid end=$((SECONDS + TIMEOUT_SECONDS))
  # Job control gives the command its own process group, so that its children end with it.
  set -m
  "$@" </dev/null >"$WORK" 2>/dev/null &
  pid=$!
  set +m
  CHILD=$pid
  while kill -0 "$pid" 2>/dev/null; do
    if [ $SECONDS -ge $end ]; then
      kill -KILL -- "-$pid" 2>/dev/null
      wait "$pid" 2>/dev/null
      CHILD=''
      return 124
    fi
    sleep 0.1
  done
  CHILD=''
  wait "$pid"
}

clean() {
  local s=${1//[[:cntrl:]]/?}
  CLEAN=${s:--}
}

# item <size or ?> <disk|other> <name> <path> <remark>
item() {
  local name path
  clean "$3" && name=$CLEAN
  clean "$4" && path=$CLEAN
  clean "$5"
  printf 'item\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$name" "$path" "$CLEAN" >>"$NEW"
}

# disk_of <path>: sets DISK_ID
disk_of() {
  df_of "$1" || return 1
  DISK_ID=$DF_DEVICE
  # Git Bash names each mounted folder, such as "C:/acme/Temp" for /tmp. Network paths have no drive letter.
  if [ $PLATFORM = windows ] && [[ $DISK_ID =~ ^([A-Za-z]): ]]; then DISK_ID=${BASH_REMATCH[1]}; fi
}

# Deleting on another file system frees nothing on the disk that is reported.
where() {
  WHERE=disk
  if disk_of "$1" && [ "$DISK_ID" != "$HOME_DISK" ]; then WHERE=other; fi
}

unix_path() { cygpath -u "$1" 2>/dev/null || printf '%s\n' "$1"; }

measure_folder() {
  local name=$1 path=$2 status kb
  excluded "$path" && return 0
  if [ ! -d "$path" ]; then
    item '?' disk "$name" "$path" 'Ordner fehlt'
    return 0
  fi
  where "$path"
  limited du -sk "$path/."
  status=$?
  read -r kb _ <"$WORK"
  if [ $status = 124 ]; then
    item '?' $WHERE "$name" "$path" "Zeitgrenze $TIMEOUT_SECONDS s"
  elif ! [[ ${kb-} =~ ^[0-9]+$ ]]; then
    item '?' $WHERE "$name" "$path" 'Fehler von du'
  elif [ $status != 0 ]; then
    item "$kb" $WHERE "$name" "$path" 'mindestens, nicht alles lesbar'
  else
    item "$kb" $WHERE "$name" "$path" ''
  fi
}

measure_docker() {
  local status rows type kb unused
  command -v docker >/dev/null 2>&1 || return 0
  excluded docker && return 0
  limited docker system df --format '{{.Type}}\t{{.Size}}\t{{.Reclaimable}}'
  status=$?
  if [ $status = 124 ]; then
    item '?' disk Docker '' "Zeitgrenze $TIMEOUT_SECONDS s"
    return 0
  fi
  rows=$(awk -F '\t' '
    function kb(text, number, unit) {
      if (text !~ /^[0-9.]+ *[kKMGTP]?B/) return "?"
      number = text + 0
      unit = text
      sub(/^[0-9.]+ */, "", unit)
      unit = toupper(substr(unit, 1, 1))
      return sprintf("%.0f", number * 1000 ^ index("KMGTP", unit) / 1024)
    }
    NF == 3 { print $1 "\t" kb($2) "\t" kb($3) }' "$WORK")
  if [ $status != 0 ] || [ -z "$rows" ]; then
    item '?' disk Docker '' 'Docker antwortet nicht'
    return 0
  fi
  while IFS=$TAB read -r type kb unused; do
    case $type in
      Images) type=Docker-Images ;;
      Containers) type=Docker-Container ;;
      'Local Volumes') type=Docker-Volumes ;;
      'Build Cache') type=Docker-Build-Cache ;;
      *) type="Docker $type" ;;
    esac
    if [ "$unused" = '?' ]; then
      item "$kb" disk "$type" '' ''
    else
      size "$unused"
      item "$kb" disk "$type" '' "davon $SIZE laut Docker unbenutzt"
    fi
  done <<<"$rows"
}

# Sets CONFIGS. Sibling folders such as ~/.claude-acme are included: a session missed there would look ended.
find_configs() {
  local folder real known
  CONFIGS=()
  split_list "${CLAUDE_CONFIG_DIR-};${RUNNER_CHECK_CONFIG_DIRS-}"
  for folder in "$HOME"/.claude "$HOME"/.claude-* ${LIST[@]+"${LIST[@]}"}; do
    [ -d "$folder/sessions" ] || [ -d "$folder/projects" ] || continue
    real=$(cd -P "$folder" && pwd) || continue
    for known in ${CONFIGS[@]+"${CONFIGS[@]}"}; do
      [ "$known" != "$real" ] || continue 2
    done
    CONFIGS[${#CONFIGS[@]}]=$real
  done
}

# Prints "<Windows PID> <start as FILETIME>" for the given PIDs. ps -W shows no exact start time.
windows_starts() {
  local ids
  ids=$(printf '%s,' "$@")
  # shellcheck disable=SC2016 # the variables belong to PowerShell
  limited powershell.exe -NoProfile -NonInteractive -Command \
    "Get-Process -Id ${ids%,} -ErrorAction SilentlyContinue |"' ForEach-Object { "$($_.Id) $($_.StartTime.ToFileTimeUtc())" }'
  tr -d '\r' <"$WORK"
}

# start_text <text>: sets START to the text with single spaces, fails for anything but "Tue Dec 29 09:39:59 2026"
start_text() {
  local words pattern='^[A-Z][a-z]{2} [A-Z][a-z]{2} [0-9]{1,2} [0-9]{2}:[0-9]{2}:[0-9]{2} [0-9]{4}$'
  read -r -a words <<<"$1"
  START=${words[*]-}
  [[ $START =~ $pattern ]]
}

# session_state <pid> <procStart> <pidDomain>: sets SESSION to running, ended or unclear
session_state() {
  local pid=$1 start=$2 domain=$3 stat actual difference
  SESSION=unclear
  case $domain in
    # The PID counts only in the PID namespace that wrote it, for example a container sharing the folder.
    linux:*)
      [ $PLATFORM = linux ] || return 0
      [ "$domain" = "linux:$(cat /etc/machine-id 2>/dev/null):$(readlink /proc/self/ns/pid)" ] || return 0
      ;;
  esac
  case $PLATFORM in
    linux)
      [ -r /proc/self/stat ] || return 0
      if [ ! -e "/proc/$pid" ]; then
        SESSION=ended
        return 0
      fi
      { stat=$(<"/proc/$pid/stat"); } 2>/dev/null || return 0
      # The command name may contain spaces and brackets, field 22 is the 20th after it.
      # shellcheck disable=SC2086
      set -- ${stat##*) }
      actual=${20-}
      [[ $actual =~ ^[0-9]+$ && $start =~ ^[0-9]+$ ]] || return 0
      if [ "$actual" = "$start" ]; then SESSION=running; else SESSION=ended; fi
      ;;
    windows)
      [[ $NL$WINDOWS_PIDS$NL == *"$NL"[0-9]* ]] || return 0
      if [[ $NL$WINDOWS_PIDS$NL != *"$NL$pid$NL"* ]]; then
        SESSION=ended
        return 0
      fi
      actual=$(awk -v pid="$pid" '$1 == pid { print $2 }' <<<"$WINDOWS_STARTS")
      [[ $actual =~ ^[1-9][0-9]{17}$ && $start =~ ^[1-9][0-9]{17}$ ]] || return 0
      # Two seconds of tolerance, because rounding must not end a running session.
      difference=$((actual - start))
      if [ ${difference#-} -le 20000000 ]; then SESSION=running; else SESSION=ended; fi
      ;;
    macos)
      ps -p $$ >/dev/null 2>&1 || return 0
      if ! ps -p "$pid" >/dev/null 2>&1; then
        SESSION=ended
        return 0
      fi
      start_text "$start" || return 0
      start=$START
      start_text "$(TZ=UTC ps -o lstart= -p "$pid" 2>/dev/null)" || return 0
      actual=$START
      # Claude Code writes UTC. Local time is accepted too, so that a version that writes it ends no running session.
      start_text "$(ps -o lstart= -p "$pid" 2>/dev/null)" || return 0
      if [ "$start" = "$actual" ] || [ "$start" = "$START" ]; then SESSION=running; else SESSION=ended; fi
      ;;
    *)
      ps -p $$ >/dev/null 2>&1 || return 0
      # The format of procStart is not known here, so a reused PID counts as running.
      if ps -p "$pid" >/dev/null 2>&1; then SESSION=running; else SESSION=ended; fi
      ;;
  esac
}

# Prints "<running|unclear> <sessionId>" for every session that has not ended, "blind" if one cannot be read.
list_sessions() {
  local config file json pid id start domain found=0 pids=()
  local pid_pattern='"pid": *([0-9]+)' id_pattern='"sessionId": *"([0-9a-zA-Z-]+)"'
  local start_pattern='"procStart": *"?([^",}]*)' domain_pattern='"pidDomain": *"([^"]*)"'
  if [ $PLATFORM = windows ]; then
    WINDOWS_PIDS=$(ps -W 2>/dev/null | awk '{ print ($1 ~ /^[0-9]+$/ ? $4 : $5) }')
    WINDOWS_STARTS=''
    for config in ${CONFIGS[@]+"${CONFIGS[@]}"}; do
      for file in "$config"/sessions/*.json; do
        pid=${file##*/}
        pid=${pid%.json}
        [[ $pid =~ ^[0-9]+$ && $NL$WINDOWS_PIDS$NL == *"$NL$pid$NL"* ]] && pids[${#pids[@]}]=$pid
      done
    done
    [ ${#pids[@]} = 0 ] || WINDOWS_STARTS=$(windows_starts "${pids[@]}")
  fi
  for config in ${CONFIGS[@]+"${CONFIGS[@]}"}; do
    [ -d "$config/sessions" ] || continue
    if [ ! -r "$config/sessions" ] || [ ! -x "$config/sessions" ]; then
      echo blind
      continue
    fi
    found=1
    for file in "$config"/sessions/*.json; do
      [ -e "$file" ] || continue
      json=''
      { json=$(<"$file"); } 2>/dev/null
      if ! [[ $json =~ $pid_pattern ]]; then
        # A session that ends right now removes its file.
        [ ! -e "$file" ] || echo blind
        continue
      fi
      pid=${BASH_REMATCH[1]} id='' start='' domain=''
      [[ $json =~ $id_pattern ]] && id=${BASH_REMATCH[1]}
      [[ $json =~ $start_pattern ]] && start=${BASH_REMATCH[1]}
      [[ $json =~ $domain_pattern ]] && domain=${BASH_REMATCH[1]}
      session_state "$pid" "$start" "$domain"
      [ $SESSION != ended ] || continue
      if [ -n "$id" ]; then echo "$SESSION $id"; else echo blind; fi
    done
  done
  [ $found = 1 ] || echo blind
}

# Reduces grep output to "<session> <own|named> <number>", each once.
reduce_numbers() {
  awk '
    match($0, /[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]$/) {
      number = substr($0, RSTART)
      session = $0
      sub(/\.jsonl:.*/, "", session)
      sub(/.*\//, "", session)
      line = session " " ($0 ~ /"scratchpadDirectory":"[^"]*$/ ? "own" : "named") " " number
      if (!seen[line]++) print line
    }' "$WORK"
}

# Whose folder it is stands only in the transcripts, and those also quote folders of other sessions.
measure_scratchpads() {
  local root file config sessions='' numbers='' result kind kb count path name folders blind=0 files=()
  local pattern='("scratchpadDirectory":"[^"]*)?[/\\]s[/\\]+[0-9]{12}'
  if [ $PLATFORM = windows ]; then
    root=$LOCAL_DATA/Temp
    [ -z "${CLAUDE_CODE_TMPDIR-}" ] || root=$(unix_path "$CLAUDE_CODE_TMPDIR")
    root=$root/claude/s
  else
    root=${CLAUDE_CODE_TMPDIR:-/tmp}/claude-$UID/s
  fi
  root=$(cd -P "$root" 2>/dev/null && pwd) || return 0
  where "$root"
  limited du -k -d 1 "$root"
  if [ $? = 124 ]; then
    item '?' $WHERE Scratchpads "$root" "Zeitgrenze $TIMEOUT_SECONDS s"
    return 0
  fi
  folders=$(<"$WORK")

  # Transcripts first, sessions second: a session that starts in between then counts as running, not as ended.
  for config in ${CONFIGS[@]+"${CONFIGS[@]}"}; do
    for file in "$config"/projects/*/*.jsonl; do
      [ ! -f "$file" ] || files[${#files[@]}]=$file
    done
  done
  if [ ${#files[@]} -gt 0 ]; then
    printf '%s\0' "${files[@]}" >"$WORK.files"
    # shellcheck disable=SC2016
    limited sh -c 'xargs -0 sh -c '\''grep -HoE "$0" "$@"; [ $? -le 1 ]'\'' "$1" <"$2"' sh "$pattern" "$WORK.files" ||
      blind=1
    numbers=$(reduce_numbers)
  fi

  sessions=$(list_sessions)
  case $NL$sessions$NL in *"${NL}blind$NL"*) blind=1 ;; esac
  while read -r kind name; do
    [ -n "$name" ] || continue
    for config in ${CONFIGS[@]+"${CONFIGS[@]}"}; do
      for path in "$config"/projects/*/"$name"; do
        [ -d "$path" ] || continue
        # Sub-agents of a session that has not ended may use folders which its own transcript never names.
        limited grep -rhoE "$pattern" "$path"
        [ $? -le 1 ] || blind=1
        numbers=$numbers$NL$(awk -v id="$name" '{ line = substr($0, length($0) - 11) }
          !seen[line]++ { print id, "named", line }' "$WORK")
      done
    done
  done <<<"$sessions"
  [ $blind = 0 ] || printf 'note\t%s\n' 'Sitzungen oder Transkripte nicht vollstaendig lesbar, darum gilt kein Scratchpad als beendet.' >>"$NEW"

  result=$(printf '%s\n=\n%s\n=\n%s\n' "$sessions" "$numbers" "$folders" | awk -v blind=$blind '
    $0 == "=" { part++; next }
    !part { if (NF == 2) state[$2] = (state[$2] == "running" ? "running" : $1); next }
    part == 1 && NF == 3 {
      if (state[$1] == "running") running[$3] = 1
      else if (state[$1] == "unclear") doubt[$3] = 1
      else if ($2 == "own") ended[$3] = 1
      next
    }
    part == 2 {
      size = $1
      path = $0
      sub(/^[0-9]+[ \t]+/, "", path)
      number = path
      sub(/.*\//, "", number)
      if (number !~ /^[0-9]+$/ || length(number) != 12) next
      kind = number in running ? "running" : blind || number in doubt || !(number in ended) ? "unclear" : "ended"
      print kind "\t" size "\t" path
    }' | sort -t "$TAB" -k2,2nr)

  for kind in running ended unclear; do
    kb=0 count=0
    while IFS=$TAB read -r name size path; do
      [ "$name" = $kind ] || continue
      excluded "$path" && continue
      kb=$((kb + size)) count=$((count + 1))
      if [ $kind = ended ] && [ "$size" -gt 0 ] && [ $count -le $TOP_FOLDERS ]; then
        printf 'folder\t%s\t%s\n' "$size" "${path##*/}" >>"$NEW"
      fi
    done <<<"$result"
    [ $count -gt 0 ] || continue
    case $kind in
      running) name='Scratchpads, von laufenden Sessions benutzt oder genannt' ;;
      ended) name='Scratchpads beendeter Sessions' ;;
      unclear) name='Scratchpads, Session unklar' ;;
    esac
    item $kb $WHERE "$name" "$root" "$count Ordner"
  done
}

measure_places() {
  local config folder seen=$NL
  for config in ${CONFIGS[@]+"${CONFIGS[@]}"}; do
    folder=$(cd -P "$config/projects" 2>/dev/null && pwd) || continue
    case $seen in *"$NL$folder$NL"*) continue ;; esac
    seen=$seen$folder$NL
    measure_folder Transkripte "$folder"
  done
  for folder in .cache .npm .m2/repository .gradle/caches .nuget/packages .cargo/registry go/pkg/mod; do
    [ ! -d "$HOME/$folder" ] || measure_folder Cache "$HOME/$folder"
  done
  if [ $PLATFORM = macos ]; then
    for folder in Caches Developer/Xcode/DerivedData; do
      [ ! -d "$HOME/Library/$folder" ] || measure_folder "${folder##*/}" "$HOME/Library/$folder"
    done
    folder=$HOME/Library/Developer/CoreSimulator/Devices
    [ ! -d "$folder" ] || measure_folder Simulatoren "$folder"
    folder=$HOME/Library/Containers/com.docker.docker/Data/vms
    [ ! -d "$folder" ] || measure_folder "$DOCKER_VM" "$folder"
  elif [ $PLATFORM = windows ] && [ -n "$LOCAL_DATA" ]; then
    for folder in Temp npm-cache; do
      [ ! -d "$LOCAL_DATA/$folder" ] || measure_folder "$folder" "$LOCAL_DATA/$folder"
    done
  fi
  split_list "${RUNNER_CHECK_EXTRA_DIRS-}"
  local extra=(${LIST[@]+"${LIST[@]}"})
  for folder in ${extra[@]+"${extra[@]}"}; do
    measure_folder Zusatzordner "$folder"
  done
}

lock_is_orphaned() {
  local pid time
  { read -r pid time <"$LOCK"; } 2>/dev/null
  if [[ ${pid-} =~ ^[0-9]+$ && ${time-} =~ ^[0-9]+$ ]]; then
    ! kill -0 "$pid" 2>/dev/null || [ $((NOW - time)) -gt $LOCK_MAX_SECONDS ]
  else
    # The owner writes its PID right after creating the file.
    [ -n "$(find "$LOCK" -mmin +1 2>/dev/null)" ]
  fi
}

try_lock() { (set -C && echo "$$ $NOW" >"$LOCK") 2>/dev/null; }

lock() {
  ABORTED=0
  now
  try_lock && return 0
  [ -e "$LOCK" ] && lock_is_orphaned || return 1
  # Only one process may replace an orphaned lock, otherwise the second one removes the new lock of the first.
  if ! mkdir "$LOCK.takeover" 2>/dev/null; then
    [ -z "$(find "$LOCK.takeover" -maxdepth 0 -mmin +5 2>/dev/null)" ] || rmdir "$LOCK.takeover" 2>/dev/null
    return 1
  fi
  local status=1
  if lock_is_orphaned; then
    # Replaced in one step: between removing and creating, another process could take it.
    echo "$$ $NOW" >"$LOCK.$$" && mv -f "$LOCK.$$" "$LOCK" && ABORTED=1 status=0
  fi
  rmdir "$LOCK.takeover"
  return $status
}

cleanup() {
  local pid=''
  [ -z "$CHILD" ] || kill -KILL -- "-$CHILD" 2>/dev/null
  rm -f "$NEW" "$WORK" "$WORK.files"
  { read -r pid _ <"$LOCK"; } 2>/dev/null
  [ "$pid" != $$ ] || rm -f "$LOCK"
}

# Needs the lock.
measure() {
  local started=$SECONDS finished
  NEW=$CACHE/new.$$ WORK=$CACHE/work.$$ CHILD=''
  trap cleanup EXIT
  trap 'exit 1' HUP INT TERM
  rm -f "$CACHE"/new.* "$CACHE"/work.*
  HOME_DISK=''
  ! disk_of "$HOME" || HOME_DISK=$DISK_ID
  LOCAL_DATA=${LOCALAPPDATA-}
  if [ $PLATFORM = windows ] && [ -n "$LOCAL_DATA" ]; then LOCAL_DATA=$(unix_path "$LOCAL_DATA"); fi
  : >"$NEW" || return 1
  [ $ABORTED = 0 ] || printf 'note\tDie vorige Hintergrundmessung brach ab, das hier ist die naechste.\n' >>"$NEW"
  find_configs
  measure_scratchpads
  measure_places
  measure_docker
  now
  finished=$CACHE/new.$$.done
  { echo "runner-check 1 $NOW $((SECONDS - started))" && cat "$NEW" && echo end; } >"$finished" || return 1
  # Measurements shortly after each other keep the older one, otherwise growth would vanish.
  if state_time "$STATE" && { [ $((NOW - STATE_TIME)) -ge $MIN_GAP_SECONDS ] || [ ! -e "$PREVIOUS" ]; }; then
    mv -f "$STATE" "$PREVIOUS"
  fi
  mv -f "$finished" "$STATE"
}

# --- Output -----------------------------------------------------------------

disk_text() {
  size "$TOTAL"
  local total=$SIZE
  size "$FREE"
  DISK="$SIZE frei von $total ($PERCENT % belegt), $CHANGE"
}

# Sets REST to the used space that no item explains, empty for a small share.
rest_text() {
  local kb growth where name path remark used=$((TOTAL - FREE)) known=0 unknown='' amount
  REST=''
  while IFS=$TAB read -r kb growth where name path remark; do
    [ "$where" = disk ] && [ "$name" != "$DOCKER_VM" ] || continue
    if [ "$kb" = '?' ]; then unknown=', samt den nicht gemessenen Posten'; else known=$((known + kb)); fi
  done <<<"$ROWS"
  [ $((used - known)) -ge $MIN_CHANGE_KB ] || return 0
  [ $(((used - known) * 100)) -ge $((used * MIN_REST_PERCENT)) ] || return 0
  size $((used - known))
  amount=$SIZE
  size $used
  REST="Nicht zugeordnet: etwa $amount der belegten $SIZE$unknown (Schaetzung, Posten ueberschneiden sich)."
  REST="$REST Gemessen werden nur bekannte Orte, andere Benutzerkonten fehlen. Weitere Ordner: RUNNER_CHECK_EXTRA_DIRS."
}

hook_text() {
  local kb growth where name path remark text shown=0 biggest='' ended='' grown='' most=$MIN_GROWTH_KB
  init
  check_disk record || {
    echo "runner-check: Der freie Platz liess sich nicht messen (df $HOME)."
    return 0
  }
  load_state
  disk_text
  text="runner-check: $DISK."
  if [ -n "$ALARM" ]; then
    text="runner-check WARNUNG: $DISK. $ALARM.${NL}Sag das dem User in deiner ersten Antwort und nenne die groessten Posten. Loesche, stoppe oder raeume nichts auf ohne sein ausdrueckliches Ja."
  fi
  if [ -z "$STATE_AGE" ]; then
    text="$text Groesste Posten noch nicht gemessen, die Messung laeuft im Hintergrund."
  else
    span "$STATE_AGE"
    [ -z "$ALARM" ] || text="$text${NL}Groesste Posten auf dieser Platte, Stand vor $SPAN:"
    while IFS=$TAB read -r kb growth where name path remark; do
      [ -n "$kb" ] || continue
      row_text "$kb" "$growth" "$where" "$name" "$path" "$remark"
      [ "$name" != 'Scratchpads beendeter Sessions' ] || ended=$ROW
      [ "$where" = disk ] || continue
      if [ -n "$ALARM" ]; then
        # What was not measured may be the biggest item, so it is always named.
        if [ $shown -lt $TOP_ITEMS ] || [ "$kb" = '?' ]; then text="$text$NL- $ROW"; fi
        shown=$((shown + 1))
      elif [ -z "$biggest" ] && [ "$kb" != '?' ]; then
        biggest=$ROW
      fi
      if [ "$growth" != - ] && [ "$growth" -ge "$most" ]; then most=$growth grown=$ROW; fi
    done <<<"$ROWS"
    if [ -n "$ALARM" ]; then
      rest_text
      text="$text${REST:+$NL$REST}${grown:+${NL}Am staerksten gewachsen: $grown}${ended:+${NL}Reste: $ended}"
    else
      span "$STATE_AGE"
      text="$text Stand vor $SPAN${biggest:+, groesster Posten $biggest}.${grown:+ Am staerksten gewachsen: $grown.}${ended:+ Reste: $ended.}"
    fi
  fi
  printf '%s\nVoller Bericht: Skill runner-check.\n' "$text"
  [ -z "$NOTES" ] || printf 'Hinweis: %s\n' "${NOTES//$NL/ }"
  state_is_old || echo fresh
}

start_measure() {
  # Own process group and own descriptors: the hook must neither wait for it nor take it down.
  set -m
  (
    trap '' HUP
    exec nice -n 10 bash "$SELF" measure
  ) </dev/null >/dev/null 2>&1 &
  set +m
}

run_hook() {
  local text
  # The subshell catches even an abort of Bash itself, whose message then becomes the context.
  # Only an output that ends with "fresh" needs no new measurement.
  text=$(hook_text 2>&1) || text="runner-check: Fehler, die Session ist davon nicht betroffen: ${text##*"$NL"}"
  json_text "${text%"${NL}fresh"}"
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$JSON"
  case $text in *"${NL}fresh") ;; *) start_measure ;; esac
}

run_report() {
  local kb growth where name path remark kind line waited=0
  init
  if [ "${1-}" = --fresh ]; then
    until lock; do
      if [ $waited -ge $FRESH_WAIT_SECONDS ] || [ ! -w "$CACHE" ]; then
        note 'Frische Messung nicht moeglich, das hier ist der letzte Stand.'
        waited=-1
        break
      fi
      sleep 1
      waited=$((waited + 1))
    done
    if [ $waited -ge 0 ]; then
      (measure) 2>/dev/null || note 'Frische Messung fehlgeschlagen, das hier ist der letzte Stand.'
    fi
    now
  fi
  echo 'runner-check: Bericht, es wurde nichts geaendert'
  echo
  if check_disk; then
    disk_text
    echo "Platte: $DISK"
    echo "Bewertung: ${ALARM:-unter dem Grenzwert von $LIMIT_PERCENT %}"
  else
    echo 'Platte: nicht gemessen'
  fi
  load_state
  echo
  if [ -z "$STATE_AGE" ]; then
    echo 'Posten: noch nicht gemessen, "report --fresh" misst jetzt.'
  else
    span "$STATE_AGE"
    echo "Posten, Stand vor $SPAN, Messdauer $STATE_SECONDS s:"
    while IFS=$TAB read -r kb growth where name path remark; do
      [ -n "$kb" ] || continue
      row_text "$kb" "$growth" "$where" "$name" "$path" "$remark"
      echo "- $ROW"
    done <<<"$ROWS"
    # Without free space there is no total to compare with.
    if [ -n "${FREE-}" ]; then
      rest_text
      [ -z "$REST" ] || printf '\n%s\n' "$REST"
    fi
    if grep -q '^folder' "$STATE"; then
      echo
      # Only the number: a full path in the transcript of this session would count as "in use" from then on.
      echo "Groesste Scratchpads beendeter Sessions, hoechstens $TOP_FOLDERS, nur die Ordnernummer:"
      while IFS=$TAB read -r kind kb path; do
        [ "$kind" = folder ] || continue
        size "$kb"
        echo "- $SIZE $path"
      done <"$STATE"
    fi
  fi
  if [ -n "$NOTES" ]; then
    echo
    echo 'Hinweise:'
    while IFS= read -r line; do echo "- $line"; done <<<"${NOTES%"$NL"}"
  fi
}

run_measure() {
  init
  lock || exit 0
  # A second hook may have waited while the first one measured.
  load_state
  if state_is_old; then measure; else rm -f "$LOCK"; fi
}

case ${1-} in
  hook) run_hook ;;
  measure) run_measure ;;
  report) run_report "${2-}" ;;
  *)
    echo "usage: $0 hook | report [--fresh] | measure" >&2
    exit 2
    ;;
esac
