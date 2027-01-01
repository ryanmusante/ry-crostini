#!/usr/bin/env bash
# ry-crostini.sh v9.0.3 (2027-01-01) — ARM64 Debian on ChromeOS.
# Run as the normal Linux user. The installer needs Bash, regardless of login shell.
if [ -z "${BASH_VERSION:-}" ]; then
    printf 'Bash 5 or newer is required.\n' >&2
    exit 1
fi
if (( BASH_VERSINFO[0] < 5 )); then
    printf 'Bash 5 or newer is required.\n' >&2
    exit 1
fi
if (return 0 2>/dev/null); then
    printf 'Run this installer as a program, do not source it.\n' >&2
    return 2
elif [[ -z "${BASH_SOURCE[0]:-}" ]]; then
    printf 'Run this installer from a file, not standard input.\n' >&2
    exit 2
fi
set -euo pipefail
shopt -s inherit_errexit
umask 022
export PATH=/usr/sbin:/usr/bin:/sbin:/bin:/usr/local/sbin:/usr/local/bin
unset CDPATH BASH_ENV ENV
readonly SCRIPT_NAME="ry-crostini.sh" SCRIPT_VERSION="9.0.3" EXPECTED_ARCH="aarch64"
printf -v _START_EPOCH '%(%s)T' -1
LOG_FILE=""
_LOG_READY=false
UNATTENDED=true
IS_BOOKWORM=false
VERIFY_ONLY=false
SKIP_INSTALL=false
_INSTALL_FAILURES=0
_checkpoint=0
_PROGRESS_ENABLED=false
_PROGRESS_STEP=0
_PROGRESS_LAST_ROW=0
_received_signal=""

# Signal handlers exit through cleanup with conventional status 128 + signal.
# shellcheck disable=SC2317,SC2329  # Called by signal traps.
_handle_signal() {
    _received_signal="$1"
    exit "$2"
}

# shellcheck disable=SC2317,SC2329  # EXIT trap.
cleanup() {
    local rc=$?
    trap - EXIT
    trap '' INT TERM HUP QUIT WINCH
    set +e
    _progress_cleanup
    if [[ -n "$_received_signal" ]]; then
        if $SKIP_INSTALL; then
            warn "Interrupted by SIG$_received_signal."
        else
            warn "Interrupted by SIG$_received_signal. Check package state before resuming."
        fi
    elif (( rc != 0 && rc != 3 )) && $_LOG_READY; then
        warn "Stopped with status $rc. See $LOG_FILE"
    fi
    if $_LOG_READY; then _strip_log_ansi; fi
    # Daemonized children may have inherited a duplicate descriptor.
    flock -u 9 2>/dev/null || true
    exit "$rc"
}

# Colors
if [[ -t 1 && ${TERM:-dumb} != dumb && -z "${NO_COLOR:-}" ]]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BOLD='\033[1m'
    RESET='\033[0m'
else
    RED='' GREEN='' YELLOW='' BOLD='' RESET=''
fi
readonly RED GREEN YELLOW BOLD RESET

# Progress bar — pinned to bottom of terminal via scroll region
readonly _PROGRESS_TOTAL=13

# _progress_init: reserve bottom terminal line, draw initial bar. Called once after lock+checkpoint.
# shellcheck disable=SC2317
_progress_init() {
    [[ -t 1 && ${TERM:-dumb} != dumb && -z "${CI:-}" ]] || return 0
    local rows
    rows="$(tput lines 2>/dev/null)" || return 0
    [[ "$rows" =~ ^[0-9]{1,4}$ && "$rows" -ge 5 ]] || return 0
    _PROGRESS_ENABLED=true
    _PROGRESS_LAST_ROW="$rows"
    # Reserve bottom row without homing cursor onto existing output.
    printf '\n\033[1A\0337\033[1;%dr\0338' "$((rows - 1))"
    local ckpt
    ckpt="$(get_checkpoint)"
    _progress_draw "$ckpt"
}

# _progress_draw: render progress bar on the reserved bottom line (stdout only)
# shellcheck disable=SC2317
_progress_draw() {
    $_PROGRESS_ENABLED || return 0
    local step="${1:-$_PROGRESS_STEP}"
    [[ "$step" =~ ^[0-9]+$ ]] || step=0
    if (( step > _PROGRESS_TOTAL )); then step=$_PROGRESS_TOTAL; fi
    _PROGRESS_STEP="$step"
    local rows cols pct filled empty bar_w label bar_f bar_e
    rows="$(tput lines 2>/dev/null)" || return 0
    cols="$(tput cols 2>/dev/null)" || cols=80
    [[ "$rows" =~ ^[0-9]{1,4}$ && "$cols" =~ ^[0-9]{1,4}$ ]] || return 0
    (( rows >= 5 )) || return 0
    _PROGRESS_LAST_ROW="$rows"
    if (( cols < 34 )); then
        printf '\0337\033[%d;1H\033[2K\0338' "$rows"
        return 0
    fi
    pct=$((step * 100 / _PROGRESS_TOTAL))
    label="Step ${step}/${_PROGRESS_TOTAL} (${pct}%)"
    bar_w=$((cols - ${#label} - 5))
    (( bar_w < 1 )) && bar_w=1
    filled=$((bar_w * step / _PROGRESS_TOTAL))
    empty=$((bar_w - filled))
    printf -v bar_f '%*s' "$filled" ''
    printf -v bar_e '%*s' "$empty" ''
    # Save cursor → draw on last row → restore cursor
    printf '\0337\033[%d;1H\033[2K' "$rows"
    if [[ -n "$GREEN" ]]; then
        printf ' %b[%b%b%s%b%s%b]%b %s' \
            "$BOLD" "$RESET" "$GREEN" "${bar_f// /█}" "$RESET" \
            "${bar_e// /░}" "$BOLD" "$RESET" "$label"
    else
        printf ' [%s%s] %s' "${bar_f// /#}" "${bar_e// /-}" "$label"
    fi
    printf '\0338'
}

# _progress_resize: SIGWINCH handler — update scroll region after terminal resize.
# shellcheck disable=SC2317,SC2329
_progress_resize() {
    $_PROGRESS_ENABLED || return 0
    local rows prev_row="$_PROGRESS_LAST_ROW"
    rows="$(tput lines 2>/dev/null)" || return 0
    # Floor mirrors _progress_init. Disable progress + reset scroll region if terminal <5 rows.
    if [[ ! "$rows" =~ ^[0-9]{1,4}$ || "$rows" -lt 5 ]]; then
        _PROGRESS_ENABLED=false
        printf '\0337\033[r'
        if [[ "$rows" =~ ^[1-9][0-9]*$ ]]; then
            printf '\033[%d;1H\033[2K' "$rows"
        fi
        printf '\0338'
        return
    fi
    # Reset scroll region preserving cursor, keep cursor above bottom bar, clear previous bar row if visible.
    printf '\0337\033[r\0338\n\033[1A\0337'
    if (( prev_row > 0 && prev_row != rows && prev_row <= rows )); then
        printf '\033[%d;1H\033[2K' "$prev_row"
    fi
    printf '\033[1;%dr\0338' "$((rows - 1))"
    _PROGRESS_LAST_ROW="$rows"
    _progress_draw
}

# _progress_cleanup: restore full scroll region. Called from cleanup trap.
# shellcheck disable=SC2317,SC2329
_progress_cleanup() {
    $_PROGRESS_ENABLED || return 0
    _PROGRESS_ENABLED=false
    local rows
    rows="$(tput lines 2>/dev/null)" || rows="${_PROGRESS_LAST_ROW:-24}"
    if [[ ! "$rows" =~ ^[1-9][0-9]{0,3}$ ]]; then rows=24; fi
    # Save cursor → reset scroll region → clear bar line → restore cursor
    printf '\0337\033[r\033[%d;1H\033[2K\0338' "$rows"
}

log() {
    local msg
    # printf '%(%T)T' -1 uses bash 4.2+ builtin — no date(1) fork
    printf -v msg '%(%T)T [INFO]  %s' -1 "$*"
    if $_LOG_READY; then printf '%s\n' "$msg" >> "$LOG_FILE" 2>/dev/null || true; fi
    printf '%s\n' "$msg"
}
warn() {
    local msg
    printf -v msg '%(%T)T [WARN]  %s' -1 "$*"
    if $_LOG_READY; then printf '%s\n' "$msg" >> "$LOG_FILE" 2>/dev/null || true; fi
    printf '%s\n' "$msg" >&2
}
err() {
    local msg
    printf -v msg '%(%T)T [ERROR] %s' -1 "$*"
    if $_LOG_READY; then printf '%s\n' "$msg" >> "$LOG_FILE" 2>/dev/null || true; fi
    printf '%s\n' "$msg" >&2
}
die()  { err "$*"; exit 1; }
die_usage() { err "$*"; exit 2; }

# _read_os_release: print one /etc/os-release field with fallback. Sourced in a subshell.
_read_os_release() {
    local field="$1" fallback="${2:-}"
    [[ -f /etc/os-release ]] || { printf '%s' "$fallback"; return 0; }
    (
        unset "$field"
        # shellcheck disable=SC1091
        . /etc/os-release 2>/dev/null || exit 1
        printf '%s' "${!field:-$fallback}"
    )
}

# _has_capture_dev: true if /dev/snd has any ALSA capture node (pcmC*D*c). Glob-based to avoid pipefail false-negatives.
_has_capture_dev() {
    [[ -d /dev/snd ]] || return 1
    local _dev
    for _dev in /dev/snd/pcmC*D*c; do
        [[ -e "$_dev" ]] && return 0
    done
    return 1
}

# logprintf: printf to stdout and log. Callers MUST use literal format strings.
logprintf() {
    # shellcheck disable=SC2059
    printf "$@"
    # shellcheck disable=SC2059
    printf "$@" >> "$LOG_FILE" 2>/dev/null || true
}

# _prompt: interactive prompt to stderr + log. Callers MUST use literal format strings.
_prompt() {
    local _msg _c
    # shellcheck disable=SC2059
    printf -v _msg "$@"
    # Colors follow the stdout TTY test; strip them when stderr is not a terminal
    if [[ ! -t 2 ]]; then
        for _c in "$RED" "$GREEN" "$YELLOW" "$BOLD" "$RESET"; do
            if [[ -n "$_c" ]]; then _msg="${_msg//"$(printf '%b' "$_c")"/}"; fi
        done
    fi
    printf '%s' "$_msg" >&2
    printf '%s' "$_msg" >> "$LOG_FILE" 2>/dev/null || true
}

# _strip_log_ansi: single-pass ANSI removal from log file. Called once at exit.
# shellcheck disable=SC2317,SC2329
_strip_log_ansi() {
    [[ -f "$LOG_FILE" && ! -L "$LOG_FILE" ]] || return 0
    local _tmp
    _tmp="$(mktemp -- "${LOG_FILE}.strip_XXXXXXXX")" || { warn "Cannot create tmpfile for ANSI strip"; return 1; }
    # mktemp on Linux creates 0600. Requires GNU sed for \x hex escapes (Crostini ships GNU sed).
    if LC_ALL=C sed \
        -e 's/\x1b\[[0-9:;<=>?]*[ -\/]*[@-~]//g' \
        -e 's/\x1b\][^\x07\x1b]*\x07//g' \
        -e 's/\x1b\][^\x1b]*\x1b\\//g' \
        -e 's/\x1bP[^\x1b]*\x1b\\//g' \
        -e 's/\x1b[()*+][0-9A-Za-z]//g' \
        -e 's/\x1b[0-9A-Za-z]//g' \
        -e 's/\x1b//g' -- "$LOG_FILE" > "$_tmp" 2>/dev/null; then
        mv -fT -- "$_tmp" "$LOG_FILE" 2>/dev/null || { rm -f -- "$_tmp"; warn "Cannot replace log after ANSI strip"; return 1; }
    else
        rm -f -- "$_tmp"
        warn "ANSI strip failed — log file retains escape codes"
        return 1
    fi
}

step_banner() {
    local num="$1" title="$2"
    logprintf '\n%bSTEP %s: %s%b\n\n' "$BOLD" "$num" "$title" "$RESET"
}

# Resume state is read once under the lock. Only successful install steps
# advance it. A failure freezes it until the next run, even in best-effort mode.
get_checkpoint() {
    printf '%s\n' "$_checkpoint"
}

_read_checkpoint() {
    local val size context
    [[ ! -L "$STEP_FILE" ]] || die "Refusing a symlink checkpoint."
    [[ -e "$STEP_FILE" ]] || return 0
    [[ -f "$STEP_FILE" && -O "$STEP_FILE" && -r "$STEP_FILE" ]] ||
        die "Checkpoint must be a readable regular file owned by you."
    size="$(stat -c %s -- "$STEP_FILE")" || die "Cannot inspect checkpoint."
    [[ "$size" =~ ^[1-9][0-9]?$ ]] || die "Invalid checkpoint. Use --reset."
    val="$(<"$STEP_FILE")"
    cmp -s -- "$STEP_FILE" <(printf '%s\n' "$val") || die "Malformed checkpoint. Use --reset."
    if [[ "$val" =~ ^([0-9]|1[0-3])$ ]]; then
        warn "Legacy checkpoint $val has no version, release or resource profile. Use --from-step=1 after a migration."
        _checkpoint="$val"
    elif [[ "$val" =~ ^([0-9]|10)\ (.+)$ ]]; then
        _checkpoint="${BASH_REMATCH[1]}"
        context="${BASH_REMATCH[2]}"
        [[ "$context" == "$SCRIPT_VERSION $_global_codename ${RY_TUNE_RESOURCES:-0}" ]] ||
            die "Checkpoint version, Debian release or resource profile differs. Restore the original settings or review the README and start with --from-step=1."
    else
        die "Invalid checkpoint. Use --reset."
    fi
    # Verification totals are transient. Always replay both verification steps.
    if (( _checkpoint > 10 )); then _checkpoint=10; fi
}

_save_checkpoint() (
    exec 9>&-
    local tmp=""
    trap 'if [[ -n "$tmp" ]]; then rm -f -- "$tmp" 2>/dev/null || true; fi' EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 131' QUIT
    trap 'exit 143' TERM
    [[ ! -L "$STEP_FILE" && ( ! -e "$STEP_FILE" || -f "$STEP_FILE" ) ]] ||
        die "Invalid checkpoint destination."
    tmp="$(mktemp -- "${STEP_FILE}.tmp.XXXXXXXX")" || die "Cannot stage checkpoint."
    printf '%s %s %s %s\n' "$1" "$SCRIPT_VERSION" "$_global_codename" "${RY_TUNE_RESOURCES:-0}" \
        > "$tmp" || die "Cannot write checkpoint."
    mv -fT -- "$tmp" "$STEP_FILE" || die "Cannot publish checkpoint."
    tmp=""
    trap - EXIT
)

set_checkpoint() {
    _progress_draw "$1"
    if (( _INSTALL_FAILURES > 0 )); then
        warn "Step $1 reached with incomplete setup. Checkpoint held at $_checkpoint because required work failed."
        return 0
    fi
    _save_checkpoint "$1"
    _checkpoint=$1
    log "Step $1 complete."
}

should_run_step() {
    (( $1 > _checkpoint ))
}

# Keep package-manager diagnostics visible, including loader and dpkg errors.
run() {
    local -a pipeline_rc
    log "[EXEC] $*"
    if "$@" </dev/null 9>&- 2>&1 | tee -a -- "$LOG_FILE"; then
        return 0
    else
        pipeline_rc=("${PIPESTATUS[@]}")
    fi
    if (( pipeline_rc[1] != 0 )); then die "Cannot record output in $LOG_FILE"; fi
    warn "Command exited ${pipeline_rc[0]}: $*"
    return "${pipeline_rc[0]}"
}

# Check each existing system ancestor and file before using a root writer.
_check_system_path() {
    local item="$1" identity permissions
    while [[ "$item" != / && -n "$item" ]]; do
        [[ ! -L "$item" ]] || die "Unexpected symbolic link: $item"
        if [[ -e "$item" ]]; then
            identity="$(stat -c '%u:%a' -- "$item")" || die "Cannot inspect $item"
            permissions="${identity#*:}"
            [[ "$identity" == 0:* ]] || die "Expected root ownership: $item"
            if (( 8#$permissions & 0022 )); then die "Unsafe write permissions: $item"; fi
        fi
        [[ "$item" != "$1" || ! -e "$item" || -f "$item" ]] || die "Not a regular file: $item"
        item="${item%/*}"
    done
}

# Only recognize a version marker in the opening comment block (first 8 lines).
# Allow declarations preceding the marker in older journal and fontconfig files.
_managed_header() {
    local line count=0
    local marker='^(#|!|<!--)[[:blank:]]+'
    marker+='((.*(—|ry-crostini[.]sh)|(run-game|run-x86|gog-extract) .+)[[:blank:]]+)?'
    marker+='ry-crostini:[0-9]+[.][0-9]+[.][0-9]+[.]?([[:blank:]]|$)'
    while (( count < 8 )) && { IFS= read -r line || [[ -n "$line" ]]; }; do
        (( count += 1 ))
        if [[ $line =~ $marker ]]; then return 0; fi
        case "$line" in
            ''|'#'*|'!'*|'<?xml '*|'<!DOCTYPE fontconfig '*|'<!-- '*|'[Journal]') ;;
            *) return 1 ;;
        esac
    done
    return 1
}

# Match system drop-in retirement checks to _write_file_impl's opening-header rule.
_is_managed_system_file() {
    local path="$1" header
    [[ -f "$path" && ! -L "$path" ]] || return 1
    if [[ -r "$path" ]]; then
        header="$(LC_ALL=C head -c 8192 -- "$path" 2>/dev/null | LC_ALL=C tr -d '\0')" || return 1
    else
        header="$(LC_ALL=C sudo head -c 8192 -- "$path" 9>&- 2>/dev/null | LC_ALL=C tr -d '\0')" || return 1
    fi
    _managed_header <<< "$header"
}

# Keep temporary files local to this invocation.
# Only static, root-owned configuration locations may be written with sudo.
_write_file_impl() (
    exec 9>&-
    local dest=$1 mode=$2 scope=$3 dir tmp="" backup="" backup_pending=false existing=false header
    local -a prefix=() cleanup_prefix=()
    trap 'if [[ -n "$tmp" ]]; then "${cleanup_prefix[@]}" rm -f -- "$tmp" 2>/dev/null || true; fi
          if $backup_pending && [[ -n "$backup" ]]; then "${cleanup_prefix[@]}" rm -f -- "$backup" 2>/dev/null || true; fi' EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 131' QUIT
    trap 'exit 143' TERM
    dir="${dest%/*}"
    if [[ "$scope" == system ]]; then
        case "$dest" in
            /etc/profile.d/ry-crostini-env.sh|/etc/systemd/journald.conf.d/volatile.conf) ;;
            *) die "Unexpected system path: $dest" ;;
        esac
        _check_system_path "$dest"
        prefix=(sudo)
        cleanup_prefix=(sudo -n)
    else
        [[ "$dest" == "$HOME/"* && "$dest" != */../* ]] || die "Unexpected user path: $dest"
        local parent="$dir"
        while [[ "$parent" != "$HOME" ]]; do
            [[ "$parent" == "$HOME/"* && ! -L "$parent" ]] || die "Unsafe parent: $parent"
            parent="${parent%/*}"
        done
    fi
    [[ ! -L "$dest" && ( ! -e "$dest" || -f "$dest" ) ]] || die "Unsafe destination: $dest"
    "${prefix[@]}" mkdir -p -- "$dir" || die "Cannot create $dir"
    if [[ "$scope" == system ]]; then _check_system_path "$dest"; fi
    tmp="$("${prefix[@]}" mktemp -- "$dir/.ry-write.XXXXXXXX")" || die "Cannot stage $dest"
    "${prefix[@]}" tee -- "$tmp" >/dev/null || die "Cannot write $dest"
    "${prefix[@]}" test -s "$tmp" || die "Empty template for $dest"
    "${prefix[@]}" chmod "$mode" -- "$tmp" || die "Cannot set permissions for $dest"
    if [[ "$mode" == 700 ]]; then
        bash -n -- "$tmp" || die "Refusing a malformed launcher: $dest"
    fi
    if [[ -f "$dest" ]]; then
        if [[ "$scope" == seed ]]; then
            "${prefix[@]}" rm -f -- "$tmp" 2>/dev/null || true
            tmp=""
            trap - EXIT
            log "Preserving existing game preferences: $dest"
            return 0
        fi
        existing=true
        if [[ "$scope" == user && ! -O "$dest" ]]; then die "Not owned by you: $dest"; fi
        header="$(LC_ALL=C "${prefix[@]}" head -c 8192 -- "$dest" | LC_ALL=C tr -d '\0')" || die "Cannot inspect $dest"
        # Only a version notice in a leading comment marks a file as managed.
        if ! _managed_header <<< "$header"; then
            "${prefix[@]}" rm -f -- "$tmp" 2>/dev/null || true
            tmp=""
            trap - EXIT
            warn "Preserving unmanaged file: $dest"
            return 0
        fi
        if "${prefix[@]}" cmp -s -- "$dest" "$tmp" &&
           [[ "$("${prefix[@]}" stat -c %a -- "$dest")" == "$mode" ]]; then
            "${prefix[@]}" rm -f -- "$tmp" 2>/dev/null || true
            tmp=""
            trap - EXIT
            log "Unchanged: $dest"
            return 0
        fi
        backup_pending=true
        backup="$("${prefix[@]}" mktemp -- "${dest}.bak.XXXXXXXX")" || die "Cannot stage backup."
        "${prefix[@]}" cp -PT --preserve=mode,timestamps -- "$dest" "$backup" ||
            die "Backup failed for $dest"
        backup_pending=false
        log "Saved previous file: $backup"
    fi
    if $existing; then
        if [[ -L "$dest" ]] || ! "${prefix[@]}" cmp -s -- "$backup" "$dest"; then
            die "Destination changed during update: $dest"
        fi
        "${prefix[@]}" mv -fT -- "$tmp" "$dest" || die "Cannot replace $dest"
        tmp=""
        trap - EXIT
    else
        # Atomic first creation. Never overwrite something created by another process.
        "${prefix[@]}" ln -T -- "$tmp" "$dest" || die "Cannot create $dest"
        "${prefix[@]}" rm -f -- "$tmp" 2>/dev/null || true
        tmp=""
        trap - EXIT
    fi
    log "Wrote $dest (mode $mode)"
)
write_file() { _write_file_impl "$1" 600 user; }
write_file_exec() { _write_file_impl "$1" 700 user; }
write_file_sudo() { _write_file_impl "$1" 644 system; }

# Finish generation before opening the destination. A failed generator can
# emit part of a template before exiting, even with pipefail enabled.
_write_template() {
    local body
    case "$2" in
        gpu) body="$(_gpu_conf_content)" ;;
        pipewire) body="$(_pw_gaming_content)" ;;
        pipewire-pulse) body="$(_pw_pulse_gaming_content)" ;;
        gtk3) body="$(_gtk3_settings_content)" ;;
        gtk4) body="$(_gtk4_settings_content)" ;;
        *) die "Unknown template for $1" ;;
    esac || die "Cannot render $1"
    [[ "$body" == *@@VERSION@@* ]] || die "Missing template marker for $1"
    write_file "$1" <<< "${body//@@VERSION@@/$SCRIPT_VERSION}"
}

_seed_file() {
    local body
    body="$(cat)" || die "Cannot read game preferences for $1"
    [[ "$body" == *@@VERSION@@* ]] || die "Missing game settings marker for $1"
    _write_file_impl "$1" 600 seed <<< "${body//@@VERSION@@/$SCRIPT_VERSION}"
}

_check_dpkg_state() {
    local audit
    audit="$(sudo dpkg --audit 9>&-)" || die "Cannot audit dpkg."
    [[ -z "$audit" ]] || die "Incomplete transaction. Inspect sudo dpkg --audit before retrying."
}

# Local APT defaults can otherwise override safeguards for unattended changes.
# Force safe unpack I/O even when a separate dpkg.cfg enables unsafe-io.
readonly -a APT_CHANGE_OPTIONS=(
    --assume-yes --no-remove
    -o Acquire::Retries=3
    -o APT::Ignore-Hold=false -o APT::Get::allow-change-held-packages=false
    -o APT::Get::force-yes=false -o APT::Get::allow-downgrades=false
    -o APT::Get::AllowUnauthenticated=false
    -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold
    -o Dpkg::Options::=--no-force-unsafe-io
)

_check_failed_request() {
    _check_dpkg_state
    run sudo apt-get check || die "APT reports broken dependencies after a failed request. Resolve them before retrying."
}

# A missing optional package may be reported without failing the installation.
_install_set() {
    local required=$1 pkg failures=0
    shift
    # Step 2 handles upgrades. Re-requesting an installed package by name
    # could otherwise select an upgrade even when the package is held.
    local -a apt_cmd=(
        sudo env DEBIAN_FRONTEND=noninteractive APT_LISTCHANGES_FRONTEND=none NEEDRESTART_MODE=l
        apt-get "${APT_CHANGE_OPTIONS[@]}" --no-upgrade
    )
    if [[ "${1:-}" == --no-install-recommends ]]; then
        apt_cmd+=(--no-install-recommends)
        shift
    fi
    (( $# > 0 )) || die "Empty package selection."
    apt_cmd+=(install)
    if run "${apt_cmd[@]}" "$@"; then return 0; fi
    _check_failed_request
    if (( $# == 1 )); then
        failures=1
    else
        warn "Batch failed. Retrying packages individually."
        for pkg in "$@"; do
            if ! run "${apt_cmd[@]}" "$pkg"; then
                _check_failed_request
                warn "Install failed: $pkg"
                (( failures += 1 ))
            fi
        done
    fi
    if (( failures )); then
        if "$required"; then (( _INSTALL_FAILURES += failures )); fi
        warn "$failures of $# package requests failed."
        return 1
    fi
    return 0
}
install_pkgs_best_effort() { _install_set true "$@"; }
install_optional_pkgs() { _install_set false "$@"; }

open_chromeos_url() {
    local url=$1 opener
    for opener in garcon-url-handler xdg-open; do
        if command -v "$opener" >/dev/null &&
           timeout --kill-after=2s 10s "$opener" "$url" </dev/null 9>&- >>"$LOG_FILE" 2>&1; then
            return 0
        fi
    done
    warn "Open this link manually: $url"
}

# Report a single observation. Only fixed status labels affect the counters.
_verify_result() {
    local status="$1" label="$2" value="$3" color
    case "$status" in
        PASS) color=$GREEN;  ((_verify_pass += 1)) ;;
        WARN) color=$YELLOW; ((_verify_warn += 1)) ;;
        FAIL) color=$RED;    ((_verify_fail += 1)) ;;
        INFO) color=$RESET ;;
        *) die "Invalid verification status" ;;
    esac
    # Never interpret control characters from a driver, a filename or a config.
    logprintf '  %b%-4s%b  %-26s %s\n' "$color" "$status" "$RESET" "$label" "${value//[[:cntrl:]]/?}"
}

_probe() {
    LC_ALL=C timeout --kill-after=2s 8s "$@" </dev/null 9>&- 2>/dev/null
}

# Print readable and writable DRM render nodes, one per line.
_find_render_nodes() {
    local node found=1
    for node in /dev/dri/renderD[0-9]*; do
        if [[ -c "$node" && -r "$node" && -w "$node" ]]; then
            printf '%s\n' "$node"
            found=0
        fi
    done
    return "$found"
}

# Read the host ChromeOS milestone from classic Crostini or Baguette crosvm-tools.
_cros_milestone() {
    local val="" lsb=/opt/google/cros-containers/etc/lsb-release
    if [[ -f /dev/.cros_milestone && -r /dev/.cros_milestone ]]; then
        val="$(LC_ALL=C head -c 16 -- /dev/.cros_milestone 2>/dev/null | LC_ALL=C tr -d '[:space:]')" || val=""
    elif [[ -f "$lsb" && -r "$lsb" ]]; then
        val="$(LC_ALL=C awk -F= '$1 == "CHROMEOS_RELEASE_CHROME_MILESTONE" {
            gsub(/[[:space:]"]/, "", $2); print $2; exit
        }' "$lsb" 2>/dev/null)" || val=""
    fi
    [[ "$val" =~ ^[0-9]{1,5}$ ]] || return 1
    printf '%s\n' "$val"
}

_verify_packages() {
    local rows name arch state error version level
    local -a packages
    local -A versions=()
    # Read the local database once. A hold affects the desired state, not the
    # installation state. Ignore foreign architectures and packages needing repair.
    # shellcheck disable=SC2016  # dpkg-query interprets its own field names
    if ! rows="$(LC_ALL=C timeout --kill-after=2s 30s dpkg-query --show \
        --showformat='${Package}\t${Architecture}\t${db:Status-Status}\t${db:Status-Eflag}\t${Version}\n' \
        </dev/null 9>&- 2>/dev/null)"; then
        _verify_result FAIL dpkg-query "could not read package status"
        return
    fi
    while IFS=$'\t' read -r name arch state error version; do
        [[ "$arch" == arm64 || "$arch" == all ]] || continue
        [[ "$state" == installed && "$error" == ok && -n "$version" ]] || continue
        [[ "$name" =~ ^[a-z0-9][a-z0-9+.-]+$ ]] || continue
        versions["$name"]="$version"
    done <<< "$rows"
    if (( ${#versions[@]} == 0 )); then
        _verify_result FAIL dpkg-query "no healthy arm64 or architecture-independent packages found"
        return
    fi
    for level in FAIL WARN; do
        if [[ "$level" == FAIL ]]; then
            packages=("${DESKTOP_REQUIRED_PKGS[@]}" "${GAMING_PKGS[@]}")
        else
            packages=("${DESKTOP_OPTIONAL_PKGS[@]}")
        fi
        for name in "${packages[@]}"; do
            if [[ -n "${versions[$name]:-}" ]]; then
                _verify_result PASS "$name" "${versions[$name]}"
            elif [[ "$level" == WARN ]]; then
                _verify_result WARN "$name" "optional package absent or incomplete"
            else
                _verify_result FAIL "$name" "required package absent or incomplete"
            fi
        done
    done
}

_verify_tools() {
    # Debian installs some games in /usr/games, outside many non-login PATHs.
    # Inspect executable files without running their GUI or a version handler.
    local PATH="$PATH:/usr/games" cmd path
    local -a commands=(
        git vim nano curl wget less jq tmux screen htop ncdu strace lsof rsync file
        tree dig ssh zip unzip 7z rename wl-copy wl-paste fzf rg fdfind batcat
        gcc g++ make cmake pkg-config glxinfo xrdb pactl pavucontrol xterm gnome-disks vulkaninfo
        scummvm retroarch innoextract unar python3 qemu-x86_64 qemu-i386
    )
    if $IS_BOOKWORM; then commands+=(dosbox); else commands+=(dosbox-x); fi
    for cmd in "${commands[@]}"; do
        if path="$(type -P "$cmd")" && [[ -f "$path" && -x "$path" ]]; then
            _verify_result PASS "$cmd" "$path"
        else
            _verify_result FAIL "$cmd" "executable missing or inaccessible"
        fi
    done
    for cmd in box64 unrar; do
        if path="$(type -P "$cmd")" && [[ -f "$path" && -x "$path" ]]; then
            _verify_result INFO "$cmd" "$path"
        else
            _verify_result INFO "$cmd" "optional command unavailable"
        fi
    done
}

check_file() {
    local path="$1" label="$2"
    if [[ -f "$path" && -s "$path" && -r "$path" ]]; then
        _verify_result PASS "$label" "$path"
    else
        _verify_result FAIL "$label" "missing, empty or unreadable file at $path"
    fi
}

_verify_wrapper() {
    local name="$1" path="$HOME/.local/bin/$1" parent dir_mode header first="" marker="" expected size mode nul_count
    local LC_ALL=C rc=0
    for parent in "$HOME/.local" "$HOME/.local/bin"; do
        if [[ -L "$parent" || ! -d "$parent" || ! -O "$parent" ]]; then
            _verify_result FAIL "$name" "unexpected or untrusted launcher directory: $parent"
            return
        fi
        if ! dir_mode="$(stat -c %a -- "$parent")" || (( 8#$dir_mode & 0022 )); then
            _verify_result FAIL "$name" "unsafe permissions on launcher directory: $parent"
            return
        fi
    done
    if [[ -L "$path" || ! -O "$path" || ! -f "$path" || ! -s "$path" || ! -r "$path" || ! -x "$path" ]]; then
        _verify_result FAIL "$name" "expected an owned, regular executable at $path"
        return
    fi
    if ! mode="$(stat -c %a -- "$path")" || (( 8#$mode & 07022 )); then
        _verify_result FAIL "$name" "unsafe or unknown permissions on $path"
        return
    fi
    if ! header="$(LC_ALL=C head -c 8192 -- "$path" 2>/dev/null | LC_ALL=C tr -d '\0')" ||
       ! nul_count="$(LC_ALL=C tr -cd '\0' < "$path" 2>/dev/null | wc -c)" ||
       [[ ! "$nul_count" =~ ^[[:space:]]*[0-9]+[[:space:]]*$ ]]; then
        _verify_result FAIL "$name" "could not inspect launcher at $path"
        return
    fi
    nul_count=$((10#${nul_count//[[:space:]]/}))
    if _managed_header <<< "$header"; then
        if (( nul_count > 0 )); then
            _verify_result FAIL "$name" "unexpected NUL byte in managed launcher at $path"
        elif ! { IFS= read -r -n 256 first && IFS= read -r -n 512 marker; } < "$path" ||
           [[ "$first" != '#!/usr/bin/env bash' && "$first" != '#!/bin/bash' && "$first" != '#!/bin/bash '* ]]; then
            _verify_result FAIL "$name" "expected a Bash launcher with a version comment"
        elif ! _probe env -u BASH_ENV -u ENV bash -n -- "$path"; then
            _verify_result FAIL "$name" "Bash syntax check failed or timed out"
        elif [[ "$marker" != "# $name from ry-crostini:${SCRIPT_VERSION}" ]]; then
            if LC_ALL=C awk -v v="$SCRIPT_VERSION" 'NR<=8 && index($0, "ry-crostini:" v) {
                rest = substr($0, index($0, "ry-crostini:" v) + length("ry-crostini:" v))
                if (rest == "" || rest ~ /^[.[:blank:]]/) { found = 1; exit }
            } END { exit !found }' <<< "$header"; then
                _verify_result FAIL "$name" "marked v$SCRIPT_VERSION but differs from its template. Review before use."
            else
                _verify_result WARN "$name" "custom or older launcher at $path. Review before use."
            fi
        elif ! expected="$(_wrapper_content "$name")" || ! size="$(stat -c %s -- "$path")"; then
            _verify_result FAIL "$name" "could not compare launcher with its template"
        else
            # A here-string restores the template's final newline. The C locale
            # makes the length a byte count, including for UTF-8 shell comments.
            cmp -s -- "$path" - <<< "$expected" || rc=$?
            if (( rc == 1 )); then
                if (( size < ${#expected} + 1 )); then
                    _verify_result FAIL "$name" "truncated launcher at $path"
                else
                    _verify_result FAIL "$name" "marked v$SCRIPT_VERSION but differs from its template. Review before use."
                fi
            elif (( rc != 0 )); then
                _verify_result FAIL "$name" "could not read the launcher for comparison"
            elif [[ "$mode" != 700 ]]; then
                _verify_result WARN "$name" "launcher matches the template but has mode $mode. Expected 700."
            else
                _verify_result PASS "$name" "matches v$SCRIPT_VERSION template and passes Bash syntax check"
            fi
        fi
    else
        IFS= read -r -n 256 first <<< "$header" || true
        if (( nul_count > 0 )); then
            if [[ "$first" == '#!'* ]]; then
                _verify_result FAIL "$name" "unexpected NUL byte in script launcher at $path"
            else
                _verify_result WARN "$name" "custom unmanaged launcher at $path. Review before use."
            fi
        elif [[ "$first" == '#!/usr/bin/env bash' || "$first" == '#!/bin/bash' || "$first" == '#!/bin/bash '* ]]; then
            if _probe env -u BASH_ENV -u ENV bash -n -- "$path"; then
                _verify_result WARN "$name" "custom unmanaged Bash launcher at $path. Review before use."
            else
                _verify_result FAIL "$name" "custom Bash launcher failed syntax check or timed out"
            fi
        else
            _verify_result WARN "$name" "custom unmanaged launcher at $path. Review before use."
        fi
    fi
}

usage() {
    cat <<EOF
$SCRIPT_NAME v$SCRIPT_VERSION — Debian ARM64 in ChromeOS Linux

    bash $SCRIPT_NAME [--interactive] [--from-step=N]
    bash $SCRIPT_NAME --verify
    bash $SCRIPT_NAME --reset [--force]
    bash $SCRIPT_NAME --help | --version

Default           Resume setup or start at step 1. Back up Linux before installation.
--interactive     Review optional ChromeOS settings in step 1.
--from-step=N     Start at step 1–13. Steps 11–13 preserve install progress.
--verify          Run checks 11–13 without sudo, installs or service restarts.
--reset           Clear only this user's checkpoint. Prompts before removal.
--force           Confirm --reset without a prompt. Required off a terminal.
--upgrade-trixie  Retired. Show migration guidance and stop without changes.
--help            Print this guide.  --version prints the installer version.
--                End options. No positional arguments are accepted.

Steps
  1  Preflight and ChromeOS guidance       2  Refresh and upgrade current Debian
  3  Command-line utilities                4  Build tools and headers
  5  Graphics                              6  Audio and codecs
  7  Display settings                      8  Desktop tools and fonts
  9  Environment and resources            10  Emulators and launchers
 11  Packages, configuration and session  12  Launchers and assets
 13  Report (no independent checks)

Set RY_TUNE_RESOURCES=1 to opt into earlyoom, volatile journal and parallel make defaults.
Install progress is saved in ~/.ry-crostini-checkpoint. See README.md.
Install and verification logs are private files under ~/.ry-crostini/.

Exit 0 for success, 1 for failed checks or setup, 2 for invalid usage or
retired upgrade, 3 for no checks. HUP, INT, QUIT and TERM return 129, 130, 131 and 143.
EOF
}

# Parse the entire command before creating state, clearing a checkpoint or
# acquiring privileges. A token beyond -- must never authorize a reset.
_action=install
_force=false
_start=""
_end=false
for arg in "$@"; do
    if $_end; then die_usage "Unexpected positional argument after --"; fi
    case "$arg" in
        --) _end=true ;;
        --help|--version|--reset|--upgrade-trixie)
            [[ "$_action" == install ]] || die_usage "Choose one action."
            _action="${arg#--}" ;;
        --interactive) $UNATTENDED || die_usage "Repeated --interactive."; UNATTENDED=false ;;
        --force) if $_force; then die_usage "Repeated --force."; fi; _force=true ;;
        --verify|--from-step=*)
            [[ -z "$_start" ]] || die_usage "Choose only one of --verify and --from-step=N."
            if [[ "$arg" == --verify ]]; then _start=11; else _start="${arg#*=}"; fi
            [[ "$_start" =~ ^(0?[1-9]|1[0-3])$ ]] || die_usage "Use --from-step=N with N from 1 to 13."
            _start=$((10#$_start))
            if (( _start >= 11 )); then VERIFY_ONLY=true; fi ;;
        *) die_usage "Unknown argument. See --help for usage." ;;
    esac
done
if [[ "$_action" != install ]] && { [[ -n "$_start" ]] || ! $UNATTENDED; }; then
    die_usage "This action cannot be combined with install or verification options."
fi
if $_force && [[ "$_action" != reset ]]; then die_usage "Use --force only with --reset."; fi
if ! $UNATTENDED && [[ -n "$_start" && "$_start" != 1 ]]; then
    die_usage "Interactive guidance runs only in step 1."
fi
case "$_action" in
    help) usage; exit 0 ;;
    version) printf '%s v%s\n' "$SCRIPT_NAME" "$SCRIPT_VERSION"; exit 0 ;;
    upgrade-trixie)
        err "Automatic release upgrades were retired. No changes made."
        err "Back up Linux first. ChromeOS M147+ deprecated UI Debian upgrades and provisions Debian 13 (Trixie) in Baguette for new setups:"
        err "https://developers.google.com/chromeos/app-development/develop/news"
        err "For manual in-place migration guidance, review:"
        err "https://www.debian.org/releases/trixie/release-notes/upgrading.en.html"
        exit 2 ;;
    reset)
        if ! $_force && [[ ! -t 0 ]]; then die_usage "Non-interactive --reset requires --force."; fi ;;
esac
[[ "$EUID" -ne 0 ]] || die "Run as your normal container user."
[[ "${HOME:-}" == /* && "$HOME" != / && "$HOME" != */ && "$HOME" != *[[:cntrl:]]* &&
   "$HOME" != */.. && "$HOME" != */../* && "$HOME" != */. && "$HOME" != */./* &&
   ! -L "$HOME" && -d "$HOME" && -O "$HOME" && -w "$HOME" ]] ||
    die "Expected a writable home directory owned by the current user."
readonly STEP_FILE="$HOME/.ry-crostini-checkpoint" _LOCK_DIR="$HOME/.ry-crostini"
_xdg_config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
while [[ "$_xdg_config_home" == */ && "$_xdg_config_home" != / ]]; do
    _xdg_config_home="${_xdg_config_home%/}"
done
if [[ "$_action" == install ]]; then
    [[ "$(uname -m)" == "$EXPECTED_ARCH" && "$(dpkg --print-architecture)" == arm64 ]] ||
        die "Expected an aarch64 kernel and arm64 Debian user space."
    [[ -f /dev/.cros_milestone || -f /opt/google/cros-containers/etc/lsb-release || -d /mnt/chromeos ]] ||
        die "Cannot identify ChromeOS Linux."
    [[ "$(_read_os_release ID)" == debian ]] || die "Requires Debian."
    _global_codename="$(_read_os_release VERSION_CODENAME)" || die "Cannot read Debian release information."
    case "$_global_codename" in
        bookworm) IS_BOOKWORM=true ;;
        trixie) ;;
        *) die "This version supports Debian bookworm or trixie only." ;;
    esac
    if [[ "$_xdg_config_home" != "$HOME/.config" && "${_start:-1}" -le 11 ]]; then
        die "Custom XDG_CONFIG_HOME detected. This profile requires the default ~/.config layout."
    fi
    [[ "${RY_TUNE_RESOURCES:-0}" =~ ^[01]$ ]] || die_usage "Set RY_TUNE_RESOURCES to 0 or 1."
fi

# Lock a persistent private directory. Never unlink a lock held by another run.
command -v flock >/dev/null || die "Install util-linux for flock."
[[ ! -L "$_LOCK_DIR" ]] || die "Refusing a symlink state directory."
if [[ ! -d "$_LOCK_DIR" ]]; then
    mkdir -m 700 -- "$_LOCK_DIR" 2>/dev/null || [[ -d "$_LOCK_DIR" ]] || die "Cannot create $_LOCK_DIR."
fi
[[ ! -L "$_LOCK_DIR" && -O "$_LOCK_DIR" && -d "$_LOCK_DIR" && "$(stat -c %a -- "$_LOCK_DIR")" == 700 ]] ||
    die "Expected a private state directory (0700) owned by you."
exec 9<"$_LOCK_DIR"
flock -n 9 || die "Cannot lock $_LOCK_DIR. Another installer may be running."
if [[ -e "$HOME/.ry-crostini.lock" || -L "$HOME/.ry-crostini.lock" ]]; then
    die "Legacy lock exists. Check for an active 8.x installer before moving the old lock aside."
fi
if [[ "$_action" == reset ]]; then
    [[ ! -L "$STEP_FILE" && ( ! -e "$STEP_FILE" || ( -f "$STEP_FILE" && -O "$STEP_FILE" ) ) ]] ||
        die "Refusing to remove an unexpected checkpoint path."
    if ! $_force; then
        printf 'Remove only %s? [y/N] ' "$STEP_FILE" >&2
        if ! read -r _ans || [[ ! "$_ans" =~ ^[Yy]$ ]]; then echo "Cancelled."; exit 0; fi
    fi
    rm -f -- "$STEP_FILE" || die "Cannot clear checkpoint."
    echo "Checkpoint cleared."
    exit 0
fi

if [[ -n "$_start" ]]; then
    _checkpoint=$((_start - 1))
    if ! $VERIFY_ONLY; then
        [[ ! -e "$STEP_FILE" || -O "$STEP_FILE" ]] || die "Unexpected checkpoint owner."
        [[ ! -L "$STEP_FILE" && ( ! -e "$STEP_FILE" || -f "$STEP_FILE" ) ]] || die "Invalid checkpoint path."
    fi
else
    _read_checkpoint
fi
if ! $UNATTENDED && (( _checkpoint > 0 )); then
    warn "Resuming after step 1. Use --from-step=1 --interactive to see ChromeOS guidance."
fi
if (( _checkpoint >= 10 )); then SKIP_INSTALL=true; fi
printf -v _log_ts '%(%Y%m%d-%H%M%S)T' -1
LOG_FILE="$(mktemp -- "$_LOCK_DIR/ry-crostini-${_log_ts}-XXXXXXXX.log")" || die "Cannot create log."
_LOG_READY=true
trap cleanup EXIT
trap '_handle_signal INT 130' INT
trap '_handle_signal TERM 143' TERM
trap '_handle_signal HUP 129' HUP
trap '_handle_signal QUIT 131' QUIT
trap '_progress_resize' WINCH
log "$SCRIPT_NAME v$SCRIPT_VERSION on $_global_codename. Starting step $((_checkpoint + 1))."
log "Log file: $LOG_FILE"
if ! $SKIP_INSTALL; then
    command -v sudo >/dev/null || die "sudo is required for setup."
    sudo -v 9>&- || die "Cannot obtain sudo privileges."
    find "$_LOCK_DIR" -maxdepth 1 -type f \
        \( \( -name 'ry-crostini-????????-??????-????????.log' -mmin +10080 \) \
           -o -name 'ry-crostini-*.log.strip_*' \) \
        -delete || warn "Old log rotation failed."
fi
_progress_init

# Read package state from dpkg. Accept held packages, reject half-configured ones.
_desktop_installed() {
    local rows arch state error version
    # One name can return several architectures. Never select a foreign server
    # or compare a concatenation of versions. Accept installed packages on hold.
    # shellcheck disable=SC2016  # dpkg-query expands these field names.
    rows="$(LC_ALL=C dpkg-query --show \
        --showformat='${Architecture}\t${db:Status-Status}\t${db:Status-Eflag}\t${Version}\n' "$1" 2>/dev/null)" || return 1
    while IFS=$'\t' read -r arch state error version; do
        [[ $arch == arm64 || $arch == all ]] || continue
        [[ $state == installed && $error == ok && -n $version ]] || continue
        if [[ -z ${2:-} ]] || dpkg --compare-versions "$version" ge "$2"; then return 0; fi
    done <<< "$rows"
    return 1
}

_pulse_server_configured() {
    # A client can target a server even with no local daemon package. Look
    # for explicit settings without connecting, sourcing a file or logging a URI.
    local conf file
    if [[ -n ${PULSE_SERVER:-} ]]; then return 0; fi
    if [[ -n ${PULSE_CLIENTCONFIG:-} ]]; then
        conf=$PULSE_CLIENTCONFIG
    elif [[ -n ${PULSE_CONFIG_PATH:-} ]]; then
        conf=$PULSE_CONFIG_PATH/client.conf
    elif [[ -f "$HOME/.pulse/client.conf" ]]; then
        conf=$HOME/.pulse/client.conf
    else
        conf=$HOME/.config/pulse/client.conf
    fi
    # Prefer to retain a possible server when the client configuration is
    # ambiguous, including an isolated user drop-in or a system override.
    for file in "$conf" "$conf".d/*.conf /etc/pulse/client.conf /etc/pulse/client.conf.d/*.conf; do
        if [[ -f $file && -r $file ]] &&
           grep -Eq '^[[:space:]]*default-server[[:space:]]*=[[:space:]]*[^;#[:space:]]' -- "$file"; then
            return 0
        fi
    done
    return 1
}

_use_pipewire() {
    ! _pulse_server_configured &&
        ! _desktop_installed pulseaudio &&
        ! _desktop_installed cros-pulse-config
}

_tune_pipewire() {
    _use_pipewire && _desktop_installed pipewire 1.4 && _desktop_installed pipewire-pulse 1.4
}

_tune_wireplumber() {
    _tune_pipewire && _desktop_installed wireplumber 0.5
}

# Share config selection between seeding and verification. A new default
# must not hide a user's older RetroArch or versioned DOSBox-X settings.
_game_config_path() (
    local path
    local -a candidates=()
    case $1 in
        retroarch)
            path=$HOME/.config/retroarch/retroarch.cfg
            if [[ ! -e $path && ! -L $path && ( -e $HOME/.retroarch.cfg || -L $HOME/.retroarch.cfg ) ]]; then
                path=$HOME/.retroarch.cfg
            fi ;;
        scummvm)
            # ScummVM looks for the legacy file first, even if both exist.
            path=$HOME/.config/scummvm/scummvm.ini
            if [[ -e $HOME/.scummvmrc || -L $HOME/.scummvmrc ]]; then path=$HOME/.scummvmrc; fi ;;
        dosbox-x)
            path=$HOME/.config/dosbox-x/dosbox-x.conf
            if [[ ! -e $path && ! -L $path ]]; then
                shopt -s nullglob
                candidates=("$HOME"/.config/dosbox-x/dosbox-x-[0-9]*.conf)
                if (( ${#candidates[@]} > 0 )); then
                    path="$(printf '%s\n' "${candidates[@]}" | LC_ALL=C sort -V | awk 'END {print}')"
                fi
            fi ;;
        *) return 2 ;;
    esac
    printf '%s\n' "$path"
)

# Keep installation and verification on the same package lists, even on a resumed run.
CORE_PKGS=(
    file tree zip unzip rsync rename nano vim less jq
    git curl wget bind9-dnsutils openssh-client iputils-ping ca-certificates gnupg
    htop ncdu lsof strace psmisc tmux screen man-db bash-completion locales
    wl-clipboard ripgrep fd-find fzf bat
)
if $IS_BOOKWORM; then CORE_PKGS+=(p7zip-full); else CORE_PKGS+=(7zip); fi
if [[ ${RY_TUNE_RESOURCES:-0} == 1 ]]; then CORE_PKGS+=(earlyoom); fi
DEV_PKGS=(
    build-essential gcc g++ make cmake pkgconf autoconf automake libtool
    libssl-dev libffi-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev
    libncurses-dev libxml2-dev libxslt1-dev liblzma-dev libgdbm-dev
)
GPU_PKGS=(
    mesa-utils libgl1-mesa-dri libegl1 libgl1 libgles2 libvulkan1
    libwayland-client0 libwayland-egl1 x11-utils x11-xserver-utils
    xdg-desktop-portal xdg-desktop-portal-gtk mesa-vulkan-drivers vulkan-tools
)
AUDIO_PKGS=(
    alsa-utils libasound2-plugins pulseaudio-utils pavucontrol
    gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-alsa
)
# The extra codec library can conflict with the standard library. No forced removals.
AUDIO_OPTIONAL_PKGS=(libavcodec-extra)
_standard_codec_installed() {
    _desktop_installed libavcodec59 || _desktop_installed libavcodec61
}
THEME_PKGS=(fontconfig fonts-noto-core fonts-firacode adwaita-icon-theme)
THEME_OPTIONAL_PKGS=(
    qt5-gtk-platformtheme qt6-gtk-platformtheme
    qtwayland5 qt6-wayland gnome-themes-extra
)
GUI_PKGS=(
    xdg-utils xdg-user-dirs dbus-user-session at-spi2-core libnotify-bin xterm
    fonts-noto-cjk fonts-noto-color-emoji fonts-noto-mono fonts-liberation fonts-hack
    gnome-disk-utility
)
_desktop_inventory() {
    DESKTOP_REQUIRED_PKGS=(
        "${CORE_PKGS[@]}" "${DEV_PKGS[@]}" "${GPU_PKGS[@]}" "${AUDIO_PKGS[@]}"
        "${THEME_PKGS[@]}" "${GUI_PKGS[@]}"
    )
    if _use_pipewire; then DESKTOP_REQUIRED_PKGS+=(pipewire-audio); fi
    DESKTOP_OPTIONAL_PKGS=("${THEME_OPTIONAL_PKGS[@]}")
    if ! _standard_codec_installed; then DESKTOP_OPTIONAL_PKGS+=("${AUDIO_OPTIONAL_PKGS[@]}"); fi
}

# Create each level separately, without following links in the account tree.
_desktop_directory() {
    local part path="$HOME"
    for part in "$@"; do
        path="$path/$part"
        if [[ -L $path || ( -e $path && ! -d $path ) ]]; then
            warn "Skipping unexpected directory path: $path"
            return 1
        fi
        mkdir -p -- "$path" || { warn "Could not create $path"; return 1; }
    done
}

_gpu_conf_content() {
    cat <<'EOF'
# Mesa shader cache preference — ry-crostini:@@VERSION@@
# Keep Mesa's platform, driver, backend and XDG cache directory detection.
MESA_SHADER_CACHE_MAX_SIZE=${MESA_SHADER_CACHE_MAX_SIZE:-256M}
EOF
}

_pw_gaming_content() {
    cat <<'PWEOF'
# PipeWire 1.4+ — ry-crostini:@@VERSION@@
# 512 frames at 48 kHz represent 10.67 ms per quantum, excluding other buffers.
context.properties = {
    default.clock.rate          = 48000
    default.clock.quantum       = 512
    default.clock.min-quantum   = 512
}
context.properties.rules = [
    {   matches = [ { cpu.vm.name = !null } ]
        actions = {
            update-props = { default.clock.min-quantum = 512 }
        }
    }
]
PWEOF
}

_pw_pulse_gaming_content() {
    cat <<'PPEOF'
# PipeWire PulseAudio layer — ry-crostini:@@VERSION@@
pulse.properties = {
    pulse.min.req     = 512/48000
    pulse.min.quantum = 512/48000
}
pulse.properties.rules = [
    { matches = [ { cpu.vm.name = !null } ]
      actions = { update-props = { pulse.min.quantum = 512/48000 } }
    }
]
PPEOF
}

_gtk3_settings_content() {
    cat <<'GTK3EOF'
# GTK 3 settings — ry-crostini:@@VERSION@@
[Settings]
gtk-application-prefer-dark-theme=1
gtk-theme-name=Adwaita
gtk-icon-theme-name=Adwaita
gtk-font-name=Noto Sans 11
gtk-cursor-theme-name=Adwaita
gtk-cursor-theme-size=24
gtk-xft-antialias=1
gtk-xft-hinting=1
gtk-xft-hintstyle=hintslight
gtk-xft-rgba=none
GTK3EOF
}

_gtk4_settings_content() {
    cat <<'GTK4EOF'
# GTK 4 settings — ry-crostini:@@VERSION@@
# Omit gtk-application-prefer-dark-theme to avoid libadwaita warnings; GTK 4.16+
# follows Fontconfig automatically unless gtk-font-rendering=manual is set.
[Settings]
gtk-theme-name=Adwaita
gtk-icon-theme-name=Adwaita
gtk-font-name=Noto Sans 11
gtk-cursor-theme-name=Adwaita
gtk-cursor-theme-size=24
GTK4EOF
}

# Inspect resolved apt-config dump output for active --force-unsafe-io or --force-all.
# Handles comments, #clear directives, scalar or list keys, Binary::apt(-get):: scopes,
# named list items and comma/split forms identically across preflight and verification.
_apt_has_unsafe_dpkg_options() {
    local config="$1"
    LC_ALL=C awk -F'"' '
        tolower($1) ~ /^(binary::apt(-get)?::)?dpkg::options(::|[[:space:]]+$)/ {
            key = tolower($1)
            scope = (key ~ /^binary::apt::/) ? "a" : ((key ~ /^binary::apt-get::/) ? "g" : "d")
            option = $2
            if (option == "--force") { separate[scope] = 1; next }
            if (!separate[scope] && option !~ /^--force[-=]/) { separate[scope] = 0; next }
            separate[scope] = 0
            sub(/^--force[-=]/, "", option)
            if (option ~ /(^|,)(unsafe-io|all)(,|$)/) { found = 1; exit }
        }
        END { exit !found }
    ' <<< "$config"
}

# Run these guards even when resuming an install after step 2. Verification
# never changes package selections, refreshes indices or invokes sudo here.
_apt_preflight() {
    local available config audit holds bp_file
    available="$(df --block-size=1024 --output=avail / | awk 'NR == 2 {print $1}')" \
        || die "Cannot read free space for /"
    [[ "$available" =~ ^[0-9]{1,18}$ ]] || die "Invalid free-space reading for /"
    available=$((10#$available / 1024))
    log "Free space on / is ${available} MiB."
    # Clean ARM64 simulations exceeded 4 GiB combined files and archives on
    # Trixie. A partial run may already have most dependencies on disk.
    if should_run_step 2 && (( available < 5120 )); then
        die "Reserve at least 5 GiB free on / for a full setup. Check the Linux disk size in ChromeOS settings."
    elif (( available < 2048 )); then
        die "This installer requires at least 2 GiB free on /. Review Linux disk size in ChromeOS settings."
    elif (( available < 10240 )); then
        warn "Less than 10 GiB free. Check disk allocation before adding large games or development tools."
    fi

    # Limit inspection to dpkg arguments. Force flags can be comma-separated
    # or follow a separate --force argument. Keep proxy credentials out of logs.
    config="$(sudo apt-config dump 9>&-)" || die "Cannot inspect the active APT configuration."
    if _apt_has_unsafe_dpkg_options "$config"; then
        die "Cannot confirm safe dpkg I/O. Review APT force options including any legacy /etc/apt/apt.conf.d/90parallel."
    fi
    unset config
    audit="$(sudo dpkg --audit 9>&-)" || die "dpkg could not audit the package database."
    if [[ -n "$audit" ]]; then
        err "$audit"
        die "Resolve the issues reported by sudo dpkg --audit before retrying."
    fi
    if ! holds="$(apt-mark showhold 9>&-)"; then
        warn "Could not list package holds. No holds will be changed."
    elif [[ -n "$holds" ]]; then
        log "Preserving existing package holds. Review them with apt-mark showhold."
    fi
    if [[ -f /etc/systemd/system/ry-crostini-cros-pin.service ]]; then
        warn "Review the legacy ry-crostini-cros-pin.service. It can move ChromeOS APT sources at startup."
    fi
    for bp_file in /etc/apt/sources.list.d/bookworm-backports.list /etc/apt/sources.list.d/bookworm-backports.sources; do
        if [[ -f "$bp_file" ]]; then
            warn "Review ${bp_file##*/}. Debian updates for this suite ended on 2026-08-09."
        fi
    done
}

_apt_refresh() {
    local targets origin codename architecture component trusted found=false security_found=false
    run sudo env DEBIAN_FRONTEND=noninteractive APT_LISTCHANGES_FRONTEND=none NEEDRESTART_MODE=l \
        apt-get --error-on=any -o Acquire::Retries=3 update \
        || die "APT refresh failed. Check connectivity and enabled sources, including obsolete backports, before retrying."

    # APT resolves both .list and deb822 sources, including aliases such as
    # stable. Check downloaded binary indices before any package transaction.
    # shellcheck disable=SC2016  # Literal placeholders interpreted by APT
    targets="$(sudo apt-get indextargets --format '$(ORIGIN)|$(CODENAME)|$(ARCHITECTURE)|$(COMPONENT)|$(TRUSTED)' 'Identifier: Packages' 9>&-)" \
        || die "Cannot read APT index metadata."
    while IFS='|' read -r origin codename architecture component trusted; do
        case "$origin" in
            Debian|"Debian Backports") ;;
            *) continue ;;
        esac
        [[ "$trusted" == yes ]] || die "APT reports an untrusted Debian package index. Review your sources."
        case "$codename" in
            bookworm-backports|bookworm-backports-sloppy)
                die "Bookworm backports updates ended on 2026-08-09. Review and disable the obsolete source before retrying." ;;
            "$_global_codename")
                if [[ "$architecture" == arm64 && "$component" == main && "$origin" == Debian ]]; then
                    found=true
                fi ;;
            "${_global_codename}-security")
                if [[ "$architecture" == arm64 && "$component" == main && "$origin" == Debian ]]; then
                    security_found=true
                fi ;;
            "${_global_codename}-updates"|"${_global_codename}-backports") ;;
            *) die "Unexpected Debian suite '${codename}' (origin '${origin}') in APT for ${_global_codename}. Review apt-cache policy for mixed or unsupported suites before installing." ;;
        esac
    done <<< "$targets"
    "$found" || die "No Debian ${_global_codename} main arm64 package index found. Check apt-cache policy."
    "$security_found" || warn "No Debian ${_global_codename}-security main arm64 index enabled (common on default Baguette images). Review APT sources for security updates."
    run sudo apt-get check || die "APT reports a dependency or database error. Resolve it before installing."
}

if should_run_step 10; then
    _apt_preflight
    if [[ -n "$_start" ]]; then _save_checkpoint "$_checkpoint"; fi
fi

# Step 1: Preflight + ChromeOS integration
if should_run_step 1; then
    step_banner 1 "Crostini preflight and optional ChromeOS settings"
    log "Debian ${_global_codename}, ${EXPECTED_ARCH}, Bash ${BASH_VERSION}, user $(id -un)"
    if _ms="$(_cros_milestone)"; then
        log "ChromeOS milestone ${_ms} detected."
    fi
    unset _ms
    if [[ -d /mnt/chromeos ]]; then
        log "ChromeOS sharing directory exists at /mnt/chromeos."
    fi
    if _render_nodes="$(_find_render_nodes)"; then
        IFS= read -r _render <<< "$_render_nodes"
        log "Accessible DRM render node at ${_render}. Check the application renderer to confirm acceleration."
    else
        warn "No accessible DRM render node detected. Software rendering may be used."
    fi
    unset _render _render_nodes
    if _has_capture_dev; then
        log "A capture device is visible. Test the microphone in the intended app."
    else
        log "No direct capture device detected. ChromeOS audio may be routed through a sound server."
    fi
    if _probe systemctl --user --quiet is-active 'sommelier@*.service' 'sommelier-x@*.service'; then
        log "An active Sommelier bridge was detected."
    else
        warn "No active Sommelier service detected. Check GUI forwarding in a ChromeOS Terminal session."
    fi
    if command -v curl >/dev/null 2>&1; then
        if curl --disable --proto '=https' --tlsv1.2 --fail --silent --location --max-redirs 3 \
            --connect-timeout 3 --max-time 8 --output /dev/null \
            "https://deb.debian.org/debian/dists/${_global_codename}/InRelease" </dev/null 9>&-; then
            log "Debian mirror reachable over HTTPS."
        else
            warn "Debian mirror probe failed. APT will check the configured sources."
        fi
    fi

    # Linux shares these permissions across apps. Do not change the user's
    # groups or assume that a USB device or experimental flag is available.
    if ! $UNATTENDED; then
        _prompt '%s\n' \
            "Open Settings → About ChromeOS → Developers → Linux development environment." \
            "Review Linux disk size and allow microphone access only if needed." \
            "Share only required folders via Files → Share with Linux." \
            "Check device options for supported USB devices. Test gamepads in the intended app." \
            "Port forwarding can expose a service to other devices on your network. Leave it off unless needed." \
            "GPU features and mouse capture depend on the device, ChromeOS build and app."
        if [[ -t 0 ]]; then
            _prompt '%s' "Open Chromebook Help in a browser? [y/N] "
            if read -r -t 60 _help_answer; then
                printf '\n' >> "$LOG_FILE" 2>/dev/null || true
                if [[ "$_help_answer" =~ ^[Yy]$ ]]; then
                    open_chromeos_url "https://support.google.com/chromebook/answer/9145439"
                fi
            else
                _prompt '\n'
            fi
            unset _help_answer
            _prompt '%s' "Press Enter to continue (automatic after 5 minutes). "
            if read -r -t 300 _; then
                printf '\n' >> "$LOG_FILE" 2>/dev/null || true
            else
                _prompt '\n'
            fi
        fi
    fi
    set_checkpoint 1
fi

# Step 2: Update the installed release. Leave sources, holds, package
# removals, man-db policy and mount options under administrator control.
if should_run_step 2; then
    step_banner 2 "Refresh APT and upgrade packages on ${_global_codename} without removals"
    _apt_refresh
    run sudo env DEBIAN_FRONTEND=noninteractive APT_LISTCHANGES_FRONTEND=none NEEDRESTART_MODE=l \
        apt-get "${APT_CHANGE_OPTIONS[@]}" --with-new-pkgs upgrade \
        || die "Package upgrade failed. Review the log and sudo dpkg --audit before retrying."
    _check_dpkg_state
    run sudo apt-get check || die "Package dependencies need attention after the upgrade."
    [[ "$(_read_os_release VERSION_CODENAME)" == "$_global_codename" ]] \
        || die "The installed release changed unexpectedly. Check /etc/os-release and apt-cache policy."
    set_checkpoint 2
    log "APT may keep back packages requiring removals or held by policy."
elif should_run_step 10; then
    log "Refreshing package indices before resuming installation."
    _apt_refresh
fi

# Step 3: CLI tools and optional earlyoom
if should_run_step 3; then
    step_banner 3 "Core CLI utilities"
    install_pkgs_best_effort "${CORE_PKGS[@]}" || warn "Some core CLI packages failed"

    # Never install a user-controlled PATH result as a system-wide executable.
    for _command in fd bat; do
        if [[ $_command == fd ]]; then _target=/usr/bin/fdfind; else _target=/usr/bin/batcat; fi
        _link="/usr/local/bin/$_command"
        if [[ -x $_target && ! -e $_link && ! -L $_link ]] && ! command -v "$_command" &>/dev/null; then
            run sudo ln -sT -- "$_target" "$_link" || warn "Could not create $_link"
        fi
    done
    unset _command _target _link

    # The package can terminate applications. Preserve Debian or administrator policy.
    if [[ -f /etc/default/earlyoom && -r /etc/default/earlyoom ]] && grep -Fq 'ry-crostini:' /etc/default/earlyoom 2>/dev/null; then
        warn "Review legacy /etc/default/earlyoom. Existing process preferences have been preserved."
    fi
    if [[ ${RY_TUNE_RESOURCES:-0} == 1 ]] && _desktop_installed earlyoom; then
        if run sudo timeout --kill-after=5s 30s systemctl enable --now earlyoom.service &&
           _probe systemctl is-active --quiet earlyoom.service; then
            log "earlyoom active with existing package settings"
        else
            warn "earlyoom not confirmed active. Check systemctl status earlyoom.service."
        fi
    fi

    set_checkpoint 3
fi

# Step 4: Build essentials and development headers
if should_run_step 4; then
    step_banner 4 "Build essentials and development headers"
    install_pkgs_best_effort "${DEV_PKGS[@]}" || warn "Some development packages failed"
    set_checkpoint 4
fi

# Step 5: GPU and graphics stack
if should_run_step 5; then
    step_banner 5 "GPU and graphics stack (Mesa, Wayland, X11, Vulkan)"
    install_pkgs_best_effort "${GPU_PKGS[@]}" || warn "Some graphics packages failed"

    if _render_nodes="$(_find_render_nodes)"; then
        while IFS= read -r _node; do
            log "Accessible GPU render node: $_node"
        done <<< "$_render_nodes"
    else
        warn "No accessible GPU render node. Check ChromeOS support and container permissions."
    fi
    if [[ -n ${DISPLAY:-} ]] && command -v glxinfo &>/dev/null; then
        if _gl_info="$(_probe glxinfo -B)"; then
            _gl_renderer="$(awk '/^OpenGL renderer string:/ {sub(/^[^:]+: */, ""); print; exit}' <<<"$_gl_info")"
            log "Current GL renderer: ${_gl_renderer:-unknown}"
        else
            warn "Could not query OpenGL through this display"
        fi
    fi
    unset _node _render_nodes _gl_info _gl_renderer

    _write_template "${HOME}/.config/environment.d/gpu.conf" gpu
    set_checkpoint 5
fi

# Step 6: Audio stack
if should_run_step 6; then
    step_banner 6 "Audio clients, codecs and compatible PipeWire settings"
    # Choose the server first. pavucontrol recommends the PulseAudio daemon.
    if _use_pipewire; then
        install_pkgs_best_effort pipewire-audio || warn "PipeWire installation incomplete"
        if _desktop_installed pipewire && _desktop_installed pipewire-pulse; then
            run systemctl --user start pipewire.socket pipewire-pulse.socket ||
                warn "PipeWire sockets unavailable. Check the user session and existing unit masks."
        fi
    else
        log "Keeping the existing PulseAudio integration or configured server"
    fi

    # ALSA plugins pull in the standard FFmpeg codec library. Prefer the
    # extra variant before those clients only when no standard variant is installed.
    if _standard_codec_installed; then
        log "Keeping the installed FFmpeg codec library. Skipping the conflicting extra variant."
    else
        install_optional_pkgs "${AUDIO_OPTIONAL_PKGS[@]}" || warn "Optional extra codecs unavailable"
    fi
    install_pkgs_best_effort --no-install-recommends "${AUDIO_PKGS[@]}" || warn "Some audio packages failed"

    # No automatic restart of active streams. Use the native stack on older releases.
    if _tune_pipewire; then
        _write_template "${HOME}/.config/pipewire/pipewire.conf.d/10-ry-crostini-gaming.conf" pipewire
        _write_template "${HOME}/.config/pipewire/pipewire-pulse.conf.d/10-ry-crostini-gaming.conf" pipewire-pulse
        if _tune_wireplumber; then
            write_file "${HOME}/.config/wireplumber/wireplumber.conf.d/51-crostini-alsa.conf" <<WPEOF
# WirePlumber 0.5+ ALSA playback — ry-crostini:${SCRIPT_VERSION}
# Keep input devices, suspend behavior and driver-specific headroom unchanged.
monitor.alsa.rules = [
    {
        matches = [ { node.name = "~alsa_output[.].*" } ]
        actions = {
            update-props = {
                api.alsa.period-size = 512
                api.alsa.period-num  = 3
            }
        }
    }
]
WPEOF
        else
            log "WirePlumber 0.5+ unavailable. Skipping ALSA rules."
        fi
        log "New audio preferences apply when the relevant daemons next start"
    else
        log "Skipping PipeWire 1.4+ rules on this audio stack"
    fi

    if command -v pactl &>/dev/null && _probe pactl info >/dev/null; then
        log "PulseAudio-compatible server responded"
    else
        warn "No PulseAudio-compatible server response in this session"
    fi
    if ! _has_capture_dev; then
        log "No ALSA capture device detected. Verify microphone access in ChromeOS if needed."
    fi

    set_checkpoint 6
fi

# Step 7: Display preferences
if should_run_step 7; then
    step_banner 7 "GTK, Qt, Xft and font preferences"
    install_pkgs_best_effort "${THEME_PKGS[@]}" || warn "Some theme prerequisites failed"
    install_optional_pkgs "${THEME_OPTIONAL_PKGS[@]}" || warn "Some optional themes unavailable"

    _write_template "${HOME}/.config/gtk-3.0/settings.ini" gtk3
    _write_template "${HOME}/.config/gtk-4.0/settings.ini" gtk4

    write_file "${HOME}/.gtkrc-2.0" <<GTK2EOF
# Legacy GTK 2 theme — ry-crostini:${SCRIPT_VERSION}
gtk-theme-name="Adwaita-dark"
gtk-icon-theme-name="Adwaita"
gtk-font-name="Noto Sans 11"
gtk-cursor-theme-name="Adwaita"
gtk-cursor-theme-size=24
gtk-xft-antialias=1
gtk-xft-hinting=1
gtk-xft-hintstyle="hintslight"
gtk-xft-rgba="none"
GTK2EOF

    write_file "${HOME}/.config/environment.d/qt.conf" <<QTEOF
# Allow Qt to choose a platform and window decorations — ry-crostini:${SCRIPT_VERSION}
QT_QPA_PLATFORMTHEME=\${QT_QPA_PLATFORMTHEME:-gtk3}
QTEOF

    XRESOURCES="${HOME}/.Xresources"
    write_file "$XRESOURCES" <<XRESEOF
! X11 logical font DPI preference, independent of physical pixel density.
! ry-crostini:${SCRIPT_VERSION}
Xft.dpi: 96
Xft.antialias: true
Xft.hinting: true
Xft.hintstyle: hintslight
Xft.rgba: none
Xcursor.size: 24
Xcursor.theme: Adwaita
XRESEOF
    # Merge only our resources, without running the C preprocessor on user content.
    if [[ -n ${DISPLAY:-} && -f $XRESOURCES && -r $XRESOURCES && ! -L $XRESOURCES ]] &&
       grep -Fxq "! ry-crostini:${SCRIPT_VERSION}" "$XRESOURCES" 2>/dev/null &&
       command -v xrdb &>/dev/null; then
        run timeout --kill-after=2s 10s xrdb -nocpp -merge "$XRESOURCES" ||
            warn "Could not merge X resources on this display"
    fi
    unset XRESOURCES

    write_file "${HOME}/.config/fontconfig/fonts.conf" <<FCEOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<!-- ry-crostini:${SCRIPT_VERSION} -->
<fontconfig>
  <!-- Keep embedded bitmaps available for color emoji. -->
  <match target="font">
    <edit name="antialias" mode="assign"><bool>true</bool></edit>
    <edit name="hinting" mode="assign"><bool>true</bool></edit>
    <edit name="hintstyle" mode="assign"><const>hintslight</const></edit>
    <edit name="rgba" mode="assign"><const>none</const></edit>
    <edit name="lcdfilter" mode="assign"><const>lcdnone</const></edit>
  </match>
  <alias>
    <family>sans-serif</family>
    <prefer><family>Noto Sans</family></prefer>
  </alias>
  <alias>
    <family>serif</family>
    <prefer><family>Noto Serif</family></prefer>
  </alias>
  <alias>
    <family>monospace</family>
    <prefer><family>Fira Code</family><family>Noto Sans Mono</family></prefer>
  </alias>
</fontconfig>
FCEOF

    write_file "${HOME}/.icons/default/index.theme" <<CURSEOF
# ry-crostini:${SCRIPT_VERSION}
[Icon Theme]
Inherits=Adwaita
CURSEOF
    set_checkpoint 7
fi

# Step 8: GUI essentials
if should_run_step 8; then
    step_banner 8 "GUI essentials (xterm, session support, fonts and GNOME Disks)"
    install_pkgs_best_effort "${GUI_PKGS[@]}" || warn "Some GUI packages failed"
    if command -v fc-cache &>/dev/null; then
        run timeout --kill-after=5s 120s fc-cache || warn "Font cache update failed"
    fi
    _desktop_directory .local share applications || true
    set_checkpoint 8
fi

# Step 9: User environment and optional resource tuning
if should_run_step 9; then
    step_banner 9 "User environment, XDG directories and optional resource tuning"
    if [[ "$(locale charmap 2>/dev/null || true)" != UTF-8 ]]; then
        warn "Current locale is not UTF-8. Review locale settings for this account."
    fi
    _desktop_directory .local share || true
    _desktop_directory .local bin || true
    _desktop_directory .cache || true
    # Updates can reset entries for temporarily unavailable shared directories.
    # Initialize only when the account has no existing XDG directory settings.
    if _desktop_directory .config &&
       [[ ! -e $HOME/.config/user-dirs.dirs && ! -L $HOME/.config/user-dirs.dirs &&
          ! -e $HOME/.config/user-dirs.locale && ! -L $HOME/.config/user-dirs.locale ]] &&
       command -v xdg-user-dirs-update &>/dev/null; then
        run xdg-user-dirs-update || warn "XDG user directory initialization failed"
    fi

    _profile=/etc/profile.d/ry-crostini-env.sh
    if _is_managed_system_file "$_profile"; then
        write_file_sudo "$_profile" <<PROFILEEOF
# ry-crostini:${SCRIPT_VERSION}
# Retired. User defaults live in ~/.config/environment.d/60-ry-crostini.conf.
PROFILEEOF
    fi
    unset _profile

    # environment.d influences services started by the user manager. Shell startup varies.
    _env_body="$(cat <<ENVEOF
# User service defaults — ry-crostini:${SCRIPT_VERSION}
EDITOR=\${EDITOR:-vim}
VISUAL=\${VISUAL:-\${EDITOR}}
PAGER=\${PAGER:-less}
LESS=\${LESS:--R -F -X}
ENVEOF
    )"
    if [[ ${RY_TUNE_RESOURCES:-0} == 1 ]]; then
        _jobs="$(nproc 2>/dev/null || true)"
        if [[ ! $_jobs =~ ^[1-9][0-9]*$ ]]; then _jobs=1; fi
        if (( _jobs > 4 )); then _jobs=4; fi
        _env_body+=$'\n'"MAKEFLAGS=\${MAKEFLAGS:--j${_jobs} -l${_jobs}.0}"
        unset _jobs
    fi
    write_file "${HOME}/.config/environment.d/60-ry-crostini.conf" <<< "$_env_body"
    unset _env_body
    log "For direct wrapper commands, ensure your shell PATH includes ${HOME}/.local/bin"

    _journal=/etc/systemd/journald.conf.d/volatile.conf
    if [[ ${RY_TUNE_RESOURCES:-0} == 1 ]]; then
        warn "Requested volatile journal storage. New entries in RAM will be lost at shutdown."
        write_file_sudo "$_journal" <<JDEOF
# ry-crostini:${SCRIPT_VERSION}
[Journal]
Storage=volatile
RuntimeMaxUse=50M
RuntimeMaxFileSize=10M
JDEOF
        if _is_managed_system_file "$_journal"; then
            log "Journal policy applies on the next container start"
        fi
    elif _is_managed_system_file "$_journal"; then
        # Retire the old policy, including the audit and severity overrides.
        write_file_sudo "$_journal" <<JDEOF
# ry-crostini:${SCRIPT_VERSION}
# Follow the distribution and administrator journal policy.
JDEOF
    fi
    unset _journal

    # Never change timer policy. A mask can predate this bootstrap.
    for _timer in apt-daily-upgrade.timer apt-daily.timer fstrim.timer e2scrub_all.timer man-db.timer; do
        if [[ "$(_probe systemctl is-enabled "$_timer" || true)" == masked* ]]; then
            warn "$_timer is masked. Review this existing policy with the administrator."
        fi
    done
    unset _timer
    set_checkpoint 9
fi

# Step 10: Gaming packages and launchers
# Keep qemu-user first. Only this package needs a separate recommendation policy.
GAMING_PKGS=(qemu-user scummvm fluid-soundfont-gm innoextract unar python3 retroarch retroarch-assets)
if $IS_BOOKWORM; then GAMING_PKGS+=(dosbox); else GAMING_PKGS+=(dosbox-x); fi

# Generate the same bytes for installation and verification. The templates
# stay quoted so their shell and Python code is never run by the installer.
_wrapper_content() {
    local body
    case "$1" in
        run-x86)
            body="$(cat <<'WRAPPER'
#!/usr/bin/env bash
# run-x86 from ry-crostini:@@VERSION@@
set -euo pipefail
case "${1:-}" in
    --help)    printf 'Usage: run-x86 [--] <program-file> [args...]\nx86_64 ELF uses Box64 if available, otherwise QEMU. i386 uses QEMU.\nDynamic executables may need matching guest libraries.\n'; exit 0 ;;
    --version) printf 'run-x86 @@VTAG@@ from ry-crostini.sh\n'; exit 0 ;;
    --)        shift ;;
    -*)        printf 'run-x86: unknown option: %q\n' "$1" >&2; exit 2 ;;
esac
if [[ $# -lt 1 || -z "$1" ]]; then
    printf 'Usage: run-x86 [--] <program-file> [args...]\n' >&2
    exit 2
fi

prog="$1"
shift
# Use the exact file checked below, including when the basename starts with '-'.
[[ "$prog" == /* || "$prog" == ./* || "$prog" == ../* ]] || prog="./$prog"
if [[ ! -f "$prog" || ! -r "$prog" ]]; then
    printf 'run-x86: expected a readable regular file: %q\n' "$prog" >&2
    exit 2
fi

# Select by little-endian ELF header. The emulator validates the full executable.
_detect_arch() {
    local h
    h="$(od -An -v -tx1 -N64 -- "$1" | tr -d '[:space:]')" || return 1
    [[ "${h:0:8}" == 7f454c46 && "${h:10:4}" == 0101 && "${h:40:8}" == 01000000 ]] || return 1
    [[ "${h:32:4}" == 0200 || "${h:32:4}" == 0300 ]] || return 1
    case "${h:8:2}:${h:36:4}" in
        02:3e00)
            [[ ${#h} -ge 128 && "${h:104:4}" == 4000 && "${h:112:4}" != 0000 ]] || return 1
            printf 'x86_64\n' ;;
        01:0300)
            [[ ${#h} -ge 104 && "${h:80:4}" == 3400 && "${h:88:4}" != 0000 ]] || return 1
            printf 'i386\n' ;;
        *) return 1 ;;
    esac
}
if ! arch="$(_detect_arch "$prog")"; then
    printf 'run-x86: expected a little-endian x86_64 or i386 ELF program: %q\n' "$prog" >&2
    exit 2
fi

if [[ "$arch" == x86_64 ]] && command -v box64 >/dev/null 2>&1; then
    # Box64 rc files can override environment defaults.
    export BOX64_LOG="${BOX64_LOG:-0}" BOX64_DYNAREC_CALLRET="${BOX64_DYNAREC_CALLRET:-1}" \
        BOX64_DYNAREC_FORWARD="${BOX64_DYNAREC_FORWARD:-512}" BOX64_DYNAREC_PAUSE="${BOX64_DYNAREC_PAUSE:-1}"
    exec box64 "$prog" "$@"
fi
if command -v "qemu-$arch" >/dev/null 2>&1; then
    exec "qemu-$arch" "$prog" "$@"
fi
printf 'run-x86: no emulator for %s. Install the qemu-user package.\n' "$arch" >&2
exit 1
WRAPPER
            )" || return 1 ;;
        gog-extract)
            body="$(cat <<'GOGWRAP'
#!/usr/bin/env bash
# gog-extract from ry-crostini:@@VERSION@@
set -euo pipefail
case "${1:-}" in
    --help)    printf 'Usage: gog-extract [--] <installer> [new-output-dir]\nTrusted GOG installers only. Reads Inno Setup .exe or the data/ tree of a ZIP-backed Linux .sh.\nNever runs the installer. The destination must not exist.\n'; exit 0 ;;
    --version) printf 'gog-extract @@VTAG@@ from ry-crostini.sh\n'; exit 0 ;;
    --)        shift ;;
    -*)        printf 'gog-extract: unknown option: %q\n' "$1" >&2; exit 2 ;;
esac
if [[ $# -lt 1 || $# -gt 2 || -z "$1" || ( $# -eq 2 && -z "${2:-}" ) ]]; then
    printf 'Usage: gog-extract [--] <installer> [new-output-dir]\n' >&2
    exit 2
fi
if ! command -v python3 >/dev/null 2>&1; then
    printf 'gog-extract: python3 is required.\n' >&2
    exit 1
fi
umask 077
# Isolated mode prevents a downloaded Python module beside the installer from loading.
exec python3 -I - "$@" <<'GOGPY'
import ctypes
import errno
import lzma
import os
from pathlib import Path
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import zipfile
import zlib


class SignalInterrupt(BaseException):
    def __init__(self, signum):
        self.signum = signum


def extract_linux(src, root):
    # A MojoSetup archive can have an arbitrary shell prefix. Read only ZIP data.
    with zipfile.ZipFile(src) as archive:
        files = []
        skipped = 0
        for item in archive.infolist():
            name = item.orig_filename
            parts = name.rstrip("/").split("/")
            if ("\x00" in name or "\\" in name or
                    any(p in ("", ".", "..") for p in parts)):
                raise ValueError(f"unsafe ZIP path {name!r}")
            if parts[0] != "data" or item.is_dir():
                continue
            mode = item.external_attr >> 16
            file_type = stat.S_IFMT(mode)
            if file_type == stat.S_IFDIR:
                continue
            if file_type not in (0, stat.S_IFREG):
                skipped += 1
                continue
            if len(parts) < 2:
                raise ValueError("expected a data/ directory")
            files.append((item, root.joinpath(*parts)))
        if not files:
            raise ValueError("no regular game files in the ZIP data/ directory")
        if any(item.file_size < 0 for item, _ in files):
            raise ValueError("negative ZIP entry size")
        if sum(item.file_size for item, _ in files) > shutil.disk_usage(root).free:
            raise ValueError("insufficient disk space for game data")
        for item, dest in files:
            dest.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(item) as stream, dest.open("xb") as output:
                remaining = item.file_size
                while True:
                    chunk = stream.read(min(1048576, remaining + 1))
                    if not chunk:
                        break
                    if len(chunk) > remaining:
                        raise ValueError(f"size mismatch for {item.filename!r}")
                    output.write(chunk)
                    remaining -= len(chunk)
                if remaining != 0:
                    raise ValueError(f"size mismatch for {item.filename!r}")
                # Retain only the owner execute bit on regular Unix payloads.
                if item.create_system == 3 and (item.external_attr >> 16) & stat.S_IXUSR:
                    os.fchmod(output.fileno(), 0o700)
        if skipped:
            print(f"gog-extract: omitted {skipped} links or special entries", file=sys.stderr)


def extract_windows(src, root):
    # Inno Setup and supported GOG .bin sidecars. Leave path sanitization enabled.
    subprocess.run(["innoextract", "--gog", "--exclude-temp", "--extract", "--test",
                    "--output-dir", str(root), str(src)], check=True)
    # Path.rglob suppresses some directory read errors. Inspect every entry
    # without following links and abort on an incomplete scan.
    if not stat.S_ISDIR(root.lstat().st_mode):
        raise ValueError("expected a game directory")
    pending = [root]
    found = False
    while pending:
        with os.scandir(pending.pop()) as entries:
            for entry in entries:
                info = entry.stat(follow_symlinks=False)
                if stat.S_ISDIR(info.st_mode):
                    pending.append(entry.path)
                elif stat.S_ISREG(info.st_mode) and info.st_nlink == 1:
                    found = True
                else:
                    raise ValueError("unexpected link or special file in extracted data")
    if not found:
        raise ValueError("no regular game files extracted")


def publish(root, out):
    # Linux renameat2(2) refuses even an empty destination created concurrently.
    # Both arguments are absolute. Abort if the filesystem lacks this operation.
    libc = ctypes.CDLL(None, use_errno=True)
    move = libc.renameat2
    move.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_int, ctypes.c_char_p, ctypes.c_uint]
    move.restype = ctypes.c_int
    at_fdcwd, no_replace = -100, 1
    if move(at_fdcwd, os.fsencode(root), at_fdcwd, os.fsencode(out), no_replace):
        number = ctypes.get_errno()
        raise OSError(number, os.strerror(number), str(out))


def probe_renameat2(tmp_dir, out):
    # Fail fast before unpacking multi-GB archives onto filesystems (such as
    # Crostini 9p shares under /mnt/chromeos) that reject RENAME_NOREPLACE.
    probe_src = Path(tmp_dir) / ".probe-src"
    probe_dst = Path(tmp_dir) / ".probe-dst"
    probe_src.touch(mode=0o600, exist_ok=False)
    try:
        publish(probe_src, probe_dst)
    except OSError as err:
        if err.errno in (errno.EINVAL, errno.ENOSYS, errno.EOPNOTSUPP):
            raise OSError(
                err.errno,
                "destination filesystem does not support atomic no-replace renames (extract inside Linux files)",
                str(out),
            ) from err
        raise
    finally:
        probe_src.unlink(missing_ok=True)
        probe_dst.unlink(missing_ok=True)


def make_parents(parent, created):
    missing = []
    cur = parent
    while not os.path.lexists(cur):
        missing.append(cur)
        if cur == cur.parent:
            break
        cur = cur.parent
    for directory in reversed(missing):
        directory.mkdir()
        created.append(directory)


def cleanup_parents(created):
    for directory in reversed(created):
        try:
            directory.rmdir()
        except OSError:
            pass


def interrupt(signum, frame):
    raise SignalInterrupt(signum)


src = Path(os.path.abspath(sys.argv[1]))
out = Path(os.path.abspath(sys.argv[2] if len(sys.argv) == 3 else src.stem))
extract = {".sh": extract_linux, ".exe": extract_windows}.get(src.suffix.lower())
if not src.is_file() or extract is None:
    print("gog-extract: expected an existing .exe or .sh installer", file=sys.stderr)
    sys.exit(2)
for sig in (signal.SIGHUP, signal.SIGTERM):
    signal.signal(sig, interrupt)
created_parents = []
try:
    if os.path.lexists(out):
        raise FileExistsError(f"destination already exists: {str(out)!r}")
    if extract is extract_windows and shutil.which("innoextract") is None:
        raise RuntimeError("innoextract is required for .exe installers")
    make_parents(out.parent, created_parents)
    with tempfile.TemporaryDirectory(prefix=".gog-", dir=out.parent) as tmp:
        probe_renameat2(tmp, out)
        root = Path(tmp) / "payload"
        root.mkdir(mode=0o700)
        extract(src, root)
        publish(root, out)
except SignalInterrupt as sig_err:
    cleanup_parents(created_parents)
    sys.exit(128 + sig_err.signum)
except KeyboardInterrupt:
    cleanup_parents(created_parents)
    sys.exit(130)
except (OSError, AttributeError, ValueError, RuntimeError, EOFError, subprocess.CalledProcessError,
        zipfile.BadZipFile, zipfile.LargeZipFile, zlib.error, lzma.LZMAError) as error:
    cleanup_parents(created_parents)
    print(f"gog-extract: extraction failed: {error}", file=sys.stderr)
    sys.exit(1)
print(f"Extracted to {str(out)!r}")
GOGPY
GOGWRAP
            )" || return 1 ;;
        run-game)
            body="$(cat <<'RGWRAP'
#!/usr/bin/env bash
# run-game from ry-crostini:@@VERSION@@
set -euo pipefail
case "${1:-}" in
    --help)    printf 'Usage: run-game [--] <command> [args...]\nLooks up bare command names in PATH, then /usr/games.\nAttempts high-capacity CPU affinity and priority adjustments if available.\nSet RY_GAME_AFFINITY=0 to leave CPU selection to the scheduler.\nSets MALLOC_ARENA_MAX=2 by default and forwards MESA_GLTHREAD to mesa_glthread.\n'; exit 0 ;;
    --version) printf 'run-game @@VTAG@@ from ry-crostini.sh\n'; exit 0 ;;
    --)        shift ;;
    -*)        printf 'run-game: unknown option: %q\n' "$1" >&2; exit 2 ;;
esac
if [[ $# -lt 1 || -z "$1" ]]; then
    printf 'Usage: run-game [--] <command> [args...]\n' >&2
    exit 2
fi

# Adjust this launcher in place. Failure of a tuning hint must never prevent
# execution or cause a command to be retried after it has already run.
if command -v python3 >/dev/null 2>&1; then
    python3 -I - "$$" <<'GAMEPY' || printf 'run-game: skipped optional CPU tuning\n' >&2
import os
from pathlib import Path
import resource
import sys

pid = int(sys.argv[1])
if os.environ.get("RY_GAME_AFFINITY") != "0":
    try:
        capacity = {}
        for cpu in os.sched_getaffinity(pid):
            attr = Path(f"/sys/devices/system/cpu/cpu{cpu}/cpu_capacity")
            capacity[cpu] = int(attr.read_text())
        # A VM may expose no reliable capacity differences. Never assume core IDs.
        if capacity and 0 < min(capacity.values()) < max(capacity.values()):
            peak = max(capacity.values())
            floor = min(capacity.values())
            fastest = {cpu for cpu, value in capacity.items() if value == peak}
            if len(fastest) < 2:
                fastest = {cpu for cpu, value in capacity.items() if value > floor}
            if 2 <= len(fastest) < len(capacity):
                os.sched_setaffinity(pid, fastest)
    except (OSError, ValueError):
        pass
try:
    current = os.getpriority(os.PRIO_PROCESS, pid)
    target = max(-5, current - 5)
    if current > target:
        try:
            os.setpriority(os.PRIO_PROCESS, pid, target)
        except PermissionError:
            rlim_cur, _ = resource.getrlimit(resource.RLIMIT_NICE)
            if 0 < rlim_cur <= 40:
                soft_min = 20 - rlim_cur
                if current > soft_min:
                    os.setpriority(os.PRIO_PROCESS, pid, max(target, soft_min))
except OSError:
    pass
GAMEPY
fi
if command -v ionice >/dev/null 2>&1; then
    ionice -c 2 -n 0 -t -p "$$" 2>/dev/null || true
fi
export MALLOC_ARENA_MAX="${MALLOC_ARENA_MAX:-2}"
# Keep driver defaults unless the caller has explicitly requested GL threading.
if [[ -n "${MESA_GLTHREAD:-}" && -z "${mesa_glthread:-}" ]]; then
    export mesa_glthread="$MESA_GLTHREAD"
fi
# Some Debian game packages install here even when the session omits it
# from PATH. Preserve explicit paths and the caller's executable precedence.
if [[ "$1" != */* && -f "/usr/games/$1" && -x "/usr/games/$1" ]] &&
   ! type -P -- "$1" >/dev/null 2>&1; then
    set -- "/usr/games/$1" "${@:2}"
fi
exec -- "$@"
RGWRAP
            )" || return 1 ;;
        *) return 2 ;;
    esac
    body="${body//@@VERSION@@/$SCRIPT_VERSION}"
    body="${body//@@VTAG@@/v$SCRIPT_VERSION}"
    printf '%s\n' "$body"
}

if should_run_step 10; then
    step_banner 10 "Gaming packages, emulator defaults and launchers"
    install_pkgs_best_effort "${GAMING_PKGS[@]:1}" || warn "Some gaming packages failed"
    # Both Debian releases recommend qemu-user-binfmt. Explicit invocation needs no registration.
    install_pkgs_best_effort --no-install-recommends "${GAMING_PKGS[0]}" || warn "qemu-user install failed"

    _optional_games=(unrar)
    if ! $IS_BOOKWORM; then _optional_games+=(box64); fi
    for _game_pkg in "${_optional_games[@]}"; do
        if _candidate="$(LC_ALL=C apt-cache policy "$_game_pkg" </dev/null 9>&- 2>/dev/null | awk '/Candidate:/ {print $2}')" &&
           [[ -n "$_candidate" && "$_candidate" != "(none)" ]]; then
            install_optional_pkgs "$_game_pkg" || warn "Could not install optional package $_game_pkg"
        else
            log "No candidate for optional package $_game_pkg in configured repositories"
        fi
    done
    unset _game_pkg _candidate _optional_games

    # These files belong to the applications after first use. ScummVM also stores
    # the game library here. A version marker alone never authorizes replacement.
    _RA_CFG="$(_game_config_path retroarch)"
    if [[ ! -e "$_RA_CFG" && ! -L "$_RA_CFG" ]]; then
        _seed_file "$_RA_CFG" <<'RACFG'
# RetroArch defaults from ry-crostini:@@VERSION@@
# Debian arm64 builds use GLES. Let the frontend detect the display refresh rate.
video_driver = "gl"
video_threaded = "false"
video_vsync = "true"
video_frame_delay_auto = "false"
video_frame_delay = "0"
video_smooth = "false"
video_scale_integer = "true"

# PulseAudio or the PipeWire PulseAudio server. Latency is a request in ms.
audio_driver = "pulse"
audio_latency = "32"
input_poll_type_behavior = "2"
rewind_enable = "false"
run_ahead_enabled = "false"
savestate_file_compression = "true"
menu_driver = "rgui"
config_save_on_exit = "false"
fastforward_ratio = "3.0"
RACFG
    else
        log "Preserving existing $_RA_CFG"
    fi
    unset _RA_CFG

    _SVM_CFG="$(_game_config_path scummvm)"
    if [[ ! -e "$_SVM_CFG" && ! -L "$_SVM_CFG" ]]; then
        _svm_settings="$(cat <<'SVMCFG'
# ScummVM defaults from ry-crostini:@@VERSION@@
[scummvm]
gfx_mode=opengl
stretch_mode=pixel-perfect
aspect_ratio=true
filtering=false
vsync=true
output_rate=48000
SVMCFG
        )" || die "Cannot render ScummVM settings."
        if [[ -r /usr/share/sounds/sf2/FluidR3_GM.sf2 ]]; then
            _svm_settings+=$'\n'"$(cat <<'SVMFLUID'
music_driver=fluidsynth
soundfont=/usr/share/sounds/sf2/FluidR3_GM.sf2
fluidsynth_chorus_activate=false
fluidsynth_misc_interpolation=linear
SVMFLUID
            )" || die "Cannot render soundfont settings."
        fi
        _seed_file "$_SVM_CFG" <<< "$_svm_settings"
        unset _svm_settings
    else
        log "Preserving existing $_SVM_CFG and its game entries"
    fi
    unset _SVM_CFG

    _DBX_CFG="$(_game_config_path dosbox-x)"
    if $IS_BOOKWORM; then
        log "Using the vanilla DOSBox package on bookworm"
    elif [[ ! -e "$_DBX_CFG" && ! -L "$_DBX_CFG" ]]; then
        _seed_file "$_DBX_CFG" <<'DBXCFG'
# DOSBox-X defaults from ry-crostini:@@VERSION@@
[sdl]
output=openglnb

[render]
aspect=true

[cpu]
# Let the emulator select a compatible core for the build and guest.
core=auto
cycles=auto

[mixer]
rate=48000
DBXCFG
    else
        log "Preserving existing $_DBX_CFG"
        if [[ -f "$_DBX_CFG" && -r "$_DBX_CFG" && ! -L "$_DBX_CFG" ]] &&
           LC_ALL=C awk '
               /^[[:space:]]*\[/ {
                   in_sdl = (tolower($0) ~ /^[[:space:]]*\[sdl\][[:space:]]*([#;].*)?$/)
                   next
               }
               in_sdl && tolower($0) ~ /^[[:space:]]*(aspect|glshader)[[:space:]]*=/ {
                   found = 1; exit
               }
               END { exit !found }
           ' "$_DBX_CFG" 2>/dev/null; then
            warn "Check $_DBX_CFG manually. Move aspect and any glshader setting from [sdl] to [render]."
        fi
    fi
    unset _DBX_CFG

    _BOX64_RC="${HOME}/.box64rc"
    if ! $IS_BOOKWORM && type -P box64 >/dev/null 2>&1; then
        if [[ ! -e "$_BOX64_RC" && ! -L "$_BOX64_RC" ]]; then
            _seed_file "$_BOX64_RC" <<'RCEOF'
# Box64 defaults from ry-crostini:@@VERSION@@
# Applies only to a process named wine. Wine itself is not installed here.
[wine]
BOX64_DYNAREC_STRONGMEM=1
RCEOF
        else
            log "Preserving existing $_BOX64_RC"
        fi
    fi
    unset _BOX64_RC

    # The file writer upgrades branded wrappers and leaves unrelated scripts alone.
    for _launcher in run-x86 gog-extract run-game; do
        _rendered="$(_wrapper_content "$_launcher")" || die "Cannot render $_launcher."
        write_file_exec "${HOME}/.local/bin/$_launcher" <<< "$_rendered"
    done
    unset _launcher _rendered

    _check_dpkg_state
    run sudo apt-get check || die "Package dependency check failed after setup."
    set_checkpoint 10
fi

# Steps 11–13 share counters in memory. A later invocation cannot recover
# partial totals, so these steps never advance the on-disk install checkpoint.
_verify_pass=0
_verify_warn=0
_verify_fail=0
_full_verification=false

_verify_graphics() {
    local node nodes found=false gl renderer vendor version vk device api kind
    if nodes="$(_find_render_nodes)"; then
        while IFS= read -r node; do
            _verify_result PASS "Accessible render node" "$node"
        done <<< "$nodes"
    else
        _verify_result WARN "Render node" "no readable and writable DRM render node detected"
    fi

    # Probe the current session. Never pass arbitrary environment.d entries to env.
    if [[ -z "${DISPLAY:-}" ]]; then
        _verify_result WARN "OpenGL over X11" "DISPLAY is unset. Test inside a graphical session."
    elif gl="$(_probe glxinfo -B)"; then
        vendor="$(awk '/^OpenGL vendor string:/ {sub(/^[^:]+: */, ""); print; exit}' <<< "$gl")"
        renderer="$(awk '/^OpenGL renderer string:/ {sub(/^[^:]+: */, ""); print; exit}' <<< "$gl")"
        version="$(awk '/^OpenGL version string:/ {sub(/^[^:]+: */, ""); print; exit}' <<< "$gl")"
        _verify_result INFO "OpenGL vendor" "${vendor:-unknown}"
        _verify_result INFO "OpenGL version" "${version:-unknown}"
        case "${renderer,,}" in
            *llvmpipe*|*softpipe*|*swrast*|*swiftshader*|*lavapipe*|*software*)
                _verify_result WARN "OpenGL software renderer" "$renderer" ;;
            "") _verify_result WARN "OpenGL" "glxinfo reported no renderer" ;;
            *)
                if grep -Eq '^[[:space:]]*Accelerated:[[:space:]]+no[[:space:]]*$' <<< "$gl"; then
                    _verify_result WARN "OpenGL acceleration" "$renderer reports no acceleration"
                else
                    _verify_result PASS "OpenGL renderer reported" "$renderer"
                fi ;;
        esac
    else
        _verify_result WARN "OpenGL" "glxinfo failed or timed out. Check the display session."
    fi

    # Each device has its own API version and type. Listing a virtual GPU
    # cannot establish whether its host backend is hardware accelerated.
    if vk="$(_probe vulkaninfo --summary)"; then
        found=false
        while IFS='|' read -r device api kind; do
            [[ -n "$device" ]] || continue
            found=true
            case "${device,,} ${kind,,}" in
                *llvmpipe*|*lavapipe*|*swiftshader*|*device_type_cpu*)
                    _verify_result WARN "Vulkan software device" "$device (API $api)" ;;
                *) _verify_result INFO "Vulkan device" "$device (API $api)" ;;
            esac
        done < <(awk '
            /^[[:space:]]*GPU[0-9]+:/ {api=kind=""}
            /^[[:space:]]*apiVersion[[:space:]]*=/ {api=$3}
            /^[[:space:]]*deviceType[[:space:]]*=/ {kind=$3}
            /^[[:space:]]*deviceName[[:space:]]*=/ {
                sub(/^[^=]*=[[:space:]]*/, "")
                print $0 "|" (api ? api : "unknown") "|" kind
            }
        ' <<< "$vk")
        if ! "$found"; then _verify_result WARN Vulkan "no devices reported"; fi
    else
        _verify_result WARN Vulkan "vulkaninfo failed or timed out. Vulkan support is optional."
    fi
}

_verify_session() {
    local bridge xft live xrdb_dump unit milestone
    if milestone="$(_cros_milestone)"; then
        _verify_result INFO "ChromeOS milestone" "$milestone"
    fi
    if [[ -d /mnt/chromeos ]]; then
        _verify_result INFO "ChromeOS sharing" "/mnt/chromeos exists. Verify individual shares in Files."
    fi
    _verify_result INFO "DISPLAY" "${DISPLAY:-unset}"
    _verify_result INFO "WAYLAND_DISPLAY" "${WAYLAND_DISPLAY:-unset}"
    for bridge in sommelier sommelier-x; do
        if _probe systemctl --user is-active --quiet "${bridge}@*.service"; then
            _verify_result PASS "$bridge" "at least one active instance"
        else
            _verify_result WARN "$bridge" "no active instance confirmed. Check the user session."
        fi
    done
    if [[ -f "$HOME/.Xresources" && -r "$HOME/.Xresources" && -n "${DISPLAY:-}" ]]; then
        xft="$(awk '/^[[:space:]]*Xft\.dpi[[:space:]]*:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]*$/, ""); v=$0} END {print v}' "$HOME/.Xresources" || true)"
        if [[ -n "$xft" ]]; then
            if xrdb_dump="$(_probe xrdb -query)"; then
                live="$(awk '/^[[:space:]]*Xft\.dpi[[:space:]]*:/ {sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]*$/, ""); v=$0} END {print v}' <<< "$xrdb_dump")"
                if [[ "$live" == "$xft" ]]; then
                    _verify_result PASS "Xft DPI" "$live in both xrdb and .Xresources"
                elif [[ -n "$live" ]]; then
                    _verify_result INFO "Xft DPI" "xrdb reports $live; .Xresources requests $xft (sommelier-x does not auto-load ~/.Xresources)"
                else
                    _verify_result WARN "Xft DPI" "xrdb reports no DPI; .Xresources requests $xft (merge with xrdb -nocpp -merge ~/.Xresources)"
                fi
            else
                _verify_result WARN "Xft DPI" "xrdb query failed or timed out"
            fi
        fi
    fi
    if _has_capture_dev; then
        _verify_result INFO "ALSA capture" "capture node present. Check microphone access in the app."
    else
        _verify_result INFO "ALSA capture" "no direct node detected. Audio may use a server."
    fi
    # Connecting a client can auto-start an audio server. Inspect unit state only.
    if _use_pipewire; then
        for unit in pipewire.service pipewire-pulse.service; do
            if _probe systemctl --user is-active --quiet "$unit"; then
                _verify_result PASS "$unit" "active"
            elif _probe systemctl --user is-active --quiet "${unit%.service}.socket"; then
                _verify_result PASS "$unit" "socket active (${unit%.service}.socket listening; starts on demand)"
            else
                _verify_result WARN "$unit" "activity unconfirmed. Check the user service and audio output."
            fi
        done
        if _probe systemctl --user is-active --quiet wireplumber.service; then
            _verify_result PASS "wireplumber.service" "active"
        elif _probe systemctl --user is-active --quiet pipewire.socket &&
             [[ "$(_probe systemctl --user is-enabled wireplumber.service || true)" == enabled* ]]; then
            _verify_result INFO "wireplumber.service" "idle until pipewire.service starts on demand"
        else
            _verify_result WARN "wireplumber.service" "activity unconfirmed. Check the user service and audio output."
        fi
    elif _probe systemctl --user is-active --quiet pulseaudio.service; then
        _verify_result PASS "pulseaudio.service" "active"
    else
        _verify_result INFO "PulseAudio" "an external or on-demand server may be in use. Test with pactl info."
    fi
}

_verify_configuration() {
    local cfg="$HOME/.config" ra dbx timer state oldfile gtk field value apt_cfg apt_targets
    check_file "$cfg/environment.d/gpu.conf" "GPU preferences"
    check_file "$cfg/environment.d/qt.conf" "Qt preferences"
    check_file "$cfg/environment.d/60-ry-crostini.conf" "Session defaults"
    check_file "$cfg/gtk-3.0/settings.ini" "GTK 3 preferences"
    gtk="$cfg/gtk-3.0/settings.ini"
    if [[ -f "$gtk" && -r "$gtk" ]]; then
        for field in gtk-theme-name gtk-font-name; do
            value="$(awk -v key="$field" '
                {
                    line = $0
                    sub(/\r$/, "", line)
                    sub(/^[[:space:]]+/, "", line)
                    if (line ~ /^\[/) {
                        in_settings = (line ~ /^\[Settings\][[:space:]]*$/)
                        next
                    }
                    if (in_settings && index(line, key) == 1) {
                        rest = substr(line, length(key) + 1)
                        if (rest ~ /^[[:space:]]*=/) {
                            sub(/^[[:space:]]*=[[:space:]]*/, "", rest)
                            sub(/[[:space:]]*$/, "", rest)
                            v = rest
                        }
                    }
                }
                END { print v }
            ' "$gtk" || true)"
            _verify_result INFO "GTK 3 file / $field" "${value:-unspecified}"
        done
    fi
    check_file "$cfg/gtk-4.0/settings.ini" "GTK 4 preferences"
    check_file "$HOME/.gtkrc-2.0" "GTK 2 preferences"
    check_file "$HOME/.Xresources" "X resources"
    check_file "$cfg/fontconfig/fonts.conf" "Fontconfig"
    check_file "$HOME/.icons/default/index.theme" "Cursor theme"
    if _tune_pipewire; then
        check_file "$cfg/pipewire/pipewire.conf.d/10-ry-crostini-gaming.conf" "PipeWire preferences"
        check_file "$cfg/pipewire/pipewire-pulse.conf.d/10-ry-crostini-gaming.conf" "PipeWire Pulse preferences"
    else
        for oldfile in "$cfg/pipewire/"{pipewire,pipewire-pulse}.conf.d/10-ry-crostini-gaming.conf; do
            if [[ -f $oldfile ]]; then
                _verify_result WARN "Existing audio rule" "review $oldfile. This profile skips PipeWire tuning."
            fi
        done
    fi
    if _tune_wireplumber; then
        check_file "$cfg/wireplumber/wireplumber.conf.d/51-crostini-alsa.conf" "WirePlumber preferences"
    elif [[ -f "$cfg/wireplumber/wireplumber.conf.d/51-crostini-alsa.conf" ]]; then
        _verify_result WARN "Existing audio rule" "review 51-crostini-alsa.conf. This profile skips WirePlumber tuning."
    fi
    ra="$(_game_config_path retroarch)"
    check_file "$ra" "RetroArch settings"
    if [[ -f "$ra" && -r "$ra" && -s "$ra" ]]; then
        # Report only a unique active assignment. User files may intentionally differ.
        if awk '
            /^[[:space:]]*video_threaded[[:space:]]*=/ {
                count++
                off = ($0 ~ /^[[:space:]]*video_threaded[[:space:]]*=[[:space:]]*"false"[[:space:]]*(#.*)?$/)
            }
            END { exit !(count == 1 && off) }
        ' "$ra"; then
            _verify_result PASS "RetroArch settings" "one video_threaded = false entry"
        else
            _verify_result WARN "RetroArch settings" "review custom, missing or duplicated video_threaded entry"
        fi
    fi
    check_file "$(_game_config_path scummvm)" "ScummVM settings"
    if ! $IS_BOOKWORM; then
        dbx="$(_game_config_path dosbox-x)"
        check_file "$dbx" "DOSBox-X settings"
        if [[ $dbx != "$cfg/dosbox-x/dosbox-x.conf" ]]; then
            _verify_result WARN "DOSBox-X settings" "versioned config found at $dbx. Check which file this build loads."
        fi
        if type -P box64 >/dev/null; then check_file "$HOME/.box64rc" "Box64 settings"; fi
    fi

    if [[ ${RY_TUNE_RESOURCES:-0} == 1 ]]; then
        oldfile=/etc/systemd/journald.conf.d/volatile.conf
        check_file "$oldfile" "Journal settings"
        if [[ -f "$oldfile" && -r "$oldfile" ]] && ! grep -Eq '^[[:space:]]*Storage[[:space:]]*=[[:space:]]*volatile[[:space:]]*$' "$oldfile" 2>/dev/null; then
            _verify_result WARN "Journal settings" "volatile storage was requested but this file lacks Storage=volatile"
        fi
        if _probe systemctl is-active --quiet earlyoom.service; then
            _verify_result PASS earlyoom "service active"
        else
            _verify_result WARN earlyoom "service activity unconfirmed. Inspect systemctl status earlyoom."
        fi
    fi

    # Prior releases could suppress updates or limit diagnostics. Report such
    # settings without changing an administrator's policy.
    for timer in apt-daily.timer apt-daily-upgrade.timer fstrim.timer e2scrub_all.timer man-db.timer; do
        state="$(_probe systemctl is-enabled "$timer")" || true
        case "$timer:$state" in
            *:masked|*:masked-runtime|apt-daily*.timer:disabled)
                _verify_result WARN "$timer" "$state. Review local maintenance policy." ;;
            *) _verify_result INFO "$timer" "${state:-state unknown}" ;;
        esac
    done
    for oldfile in \
        /etc/systemd/system/ry-crostini-cros-pin.service \
        /etc/apt/sources.list.d/bookworm-backports.list \
        /etc/apt/sources.list.d/bookworm-backports.sources; do
        if [[ -f "$oldfile" ]]; then
            _verify_result WARN "Legacy configuration" "review $oldfile before updating"
        fi
    done
    if apt_cfg="$(_probe apt-config dump)"; then
        if _apt_has_unsafe_dpkg_options "$apt_cfg"; then
            _verify_result WARN "APT dpkg force policy" "active --force-unsafe-io or --force-all in APT configuration. Review apt-config dump and any legacy /etc/apt/apt.conf.d/90parallel."
        fi
    else
        _verify_result WARN "APT dpkg force policy" "could not inspect APT configuration via apt-config dump"
    fi
    # shellcheck disable=SC2016  # Literal placeholders interpreted by APT
    if apt_targets="$(_probe apt-get indextargets --format '$(ORIGIN)|$(CODENAME)|$(ARCHITECTURE)|$(COMPONENT)' 'Identifier: Packages')" &&
       grep -Fxq "Debian|${_global_codename}|arm64|main" <<< "$apt_targets" &&
       ! grep -Fxq "Debian|${_global_codename}-security|arm64|main" <<< "$apt_targets"; then
        _verify_result WARN "Debian security index" "no ${_global_codename}-security main arm64 index found (common on default Baguette images). Review APT sources."
    fi
    if [[ -f /etc/default/earlyoom && -r /etc/default/earlyoom ]] && grep -Fq 'ry-crostini:' /etc/default/earlyoom 2>/dev/null; then
        _verify_result WARN "Legacy earlyoom policy" "review /etc/default/earlyoom"
    fi
    oldfile=/etc/systemd/journald.conf.d/volatile.conf
    if [[ -f "$oldfile" && -r "$oldfile" ]] && grep -Eq '^[[:space:]]*(Audit[[:space:]]*=[[:space:]]*no|MaxLevelStore[[:space:]]*=[[:space:]]*warning)([[:space:]]|$)' "$oldfile" 2>/dev/null; then
        _verify_result WARN "Journal policy" "review $oldfile for restricted diagnostics"
    fi
}

# Step 11: Verify the selected Debian packages and the live user session.
if should_run_step 11; then
    step_banner 11 "Verification — packages, session and configuration"
    _verify_result INFO "Architecture" "$(uname -m)"
    _verify_result INFO "Kernel" "$(uname -r)"
    _verify_result INFO "OS" "$(_read_os_release PRETTY_NAME unknown)"
    _disk_avail="$(df --block-size=1M --output=avail / | awk 'NR == 2 {print $1}')" || _disk_avail=""
    if [[ "$_disk_avail" =~ ^[0-9]+$ ]]; then
        _verify_result INFO "Disk free on /" "$_disk_avail MiB"
    fi
    unset _disk_avail
    logprintf '\n%bInstalled Debian package versions%b\n' "$BOLD" "$RESET"
    _desktop_inventory
    _verify_packages
    logprintf '\n%bExecutable files%b\n' "$BOLD" "$RESET"
    _verify_tools
    logprintf '\n%bGraphics, display and audio%b\n' "$BOLD" "$RESET"
    _verify_graphics
    _verify_session
    logprintf '\n%bReadable nonempty files and policy checks%b\n' "$BOLD" "$RESET"
    _verify_configuration
    _progress_draw 11
    _full_verification=true
fi

# Step 12: Validate generated launchers without executing them.
if should_run_step 12; then
    step_banner 12 "Verification — scripts and assets"
    check_file /usr/share/sounds/sf2/FluidR3_GM.sf2 "FluidSynth GM soundfont"
    _verify_wrapper run-x86
    _verify_wrapper gog-extract
    _verify_wrapper run-game
    _progress_draw 12
fi

# Step 13: Report results. Leave the running desktop and its environment alone.
step_banner 13 "Verification summary"
if (( _INSTALL_FAILURES > 0 )); then
    _verify_result FAIL "Installation" "$_INSTALL_FAILURES required operation(s) failed. Review the log and resume."
fi
logprintf '\n%bVerification totals%b  %d passed, %d warnings, %d failed\n' \
    "$BOLD" "$RESET" "$_verify_pass" "$_verify_warn" "$_verify_fail"
logprintf 'Log file  %s\n' "$LOG_FILE"
printf -v _now_epoch '%(%s)T' -1
_elapsed=$(( _now_epoch - _START_EPOCH ))
if (( _elapsed >= 0 )); then
    logprintf 'Elapsed time  %dm %ds\n' "$((_elapsed / 60))" "$((_elapsed % 60))"
fi

if (( _verify_pass + _verify_fail + _verify_warn == 0 )); then
    log "NO CHECKS RAN. Use --verify for a full check."
    exit 3
fi
if ! "$_full_verification"; then
    log "Partial verification covered scripts and assets only. Use --verify for a full check."
fi
if (( _verify_fail > 0 )); then
    log "Verification failed. Use --verify to recheck after repairs."
    log "If upgrading from 8.x or missing earlier steps, review legacy settings and rerun with --from-step=1."
    exit 1
fi
_progress_draw 13
if ! "$VERIFY_ONLY" && "$_full_verification"; then
    rm -f -- "$STEP_FILE"
    log "Installation checkpoint cleared. Save work before shutting down Linux and reopening Terminal to reload session settings."
fi
if (( _verify_warn > 0 )); then
    log "Verification finished with warnings. Review WARN entries above."
else
    log "All checks performed passed."
fi
log "Manual session checks include glxinfo -B, vulkaninfo --summary and pactl info."
exit 0
