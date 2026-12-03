# shellcheck shell=bash disable=SC2154
# log.sh: the session log (start_log, run_log), debug lines and -d timings.
# Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.

# The session log, one per run: RUN_LOG, in the cache folder, named by the
# start time; it begins with the date and the arguments, and gets every
# permanent line (run_log). Only the newest LOGS_KEPT stay. Without a writable
# cache folder the run goes on without one.
LOGS_KEPT=10
start_log() {
    local dir="${XDG_CACHE_HOME:-$HOME/.cache}/update-tools" stamp
    local -a logs
    printf -v stamp '%(%F_%H-%M-%S)T' "$NOW"
    if ! { mkdir -p "$dir" && : > "$dir/session-$stamp.log"; } 2>/dev/null; then
        echo "${0##*/}: can't write a session log in $(tilde "$dir"), going on without one" >&2
        return 0
    fi
    RUN_LOG="$dir/session-$stamp.log"
    printf -v stamp '%(%F %H:%M:%S)T' "$NOW"
    run_log "update-tools${*:+ $*}, $stamp"
    logs=("$dir"/session-*.log)
    (( ${#logs[@]} > LOGS_KEPT )) && rm -f "${logs[@]:0:${#logs[@]}-LOGS_KEPT}"
    return 0
}

# Copies a permanent line, plain, to the session log (RUN_LOG, start_log).
run_log() {
    [[ -n "${RUN_LOG:-}" ]] && printf '%s\n' "$*" >> "$RUN_LOG"
    return 0
}

case "${DEBUG:-0}" in 0|"") DEBUG=0 ;; *) DEBUG=1 ;; esac

# A decision-trace line. It goes through say, so never call it inside $(...)
# (it would be captured) or while curl owns line 2.
debug() {
    (( DEBUG )) || return 0
    say "  · ${PROGRESS_LABEL:-}: $*"
}

# timed's report files, innermost last, so the EXIT trap can remove them
TIMED_FILES=()

# timed LABEL CMD...: run CMD in this shell; with -d, report how long it took,
# measured with bash's time keyword. The report goes to a temp file so it can't
# land in the status block; CMD's own stderr is untouched. An empty LABEL means
# the item being handled.
timed() {
    local label="$1" rc tf took
    shift
    if (( ! DEBUG )); then "$@"; return; fi
    tf=$(mktemp)
    TIMED_FILES+=("$tf")
    local TIMEFORMAT='%3R %3U %3S'
    { time "$@" 2>&3; } 3>&2 2>"$tf"
    rc=$?
    # bash 5.3 can print a rounding carry as ':' ("0.:0" for 1.00), so read each
    # digit by its value instead of trusting the text
    took=$(awk '
        function sec(x,   i, n, v, p) {
            n = index(x, "."); if (!n) return x + 0
            v = substr(x, 1, n - 1) + 0; p = 1
            for (i = n + 1; i <= length(x); i++) { p /= 10; v += (index("0123456789:", substr(x, i, 1)) - 1) * p }
            return v }
        function fmt(v) { return v >= 60 ? sprintf("%dm%.2fs", int(v / 60), v - 60 * int(v / 60)) : sprintf("%.2fs", v) }
        { printf "%s (user %s, sys %s)", fmt(sec($1)), fmt(sec($2)), fmt(sec($3)) }' "$tf")
    rm -f "$tf"
    unset 'TIMED_FILES[-1]'
    commit_final   # the item's result line first, then its time
    say "  · ${label:-${PROGRESS_LABEL:-}}: took $took"
    return "$rc"
}
