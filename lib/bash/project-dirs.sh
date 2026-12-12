# Directory discovery and stdin handling shared by gits and makes.

project_short_options() {
    local word=$1 switches=$2 options_with_values=$3 flags argument i
    local pattern="^-([$switches]*)([$options_with_values].*)?$"
    ((${#word} > 2)) && [[ $word =~ $pattern ]] || return 1
    flags=${BASH_REMATCH[1]}
    argument=${BASH_REMATCH[2]}
    short=()
    for ((i=0; i<${#flags}; i++)); do
        short+=("-${flags:i:1}")
    done
    if [[ -n $argument ]]; then
        short+=("-${argument:0:1}")
        [[ ${#argument} == 1 ]] || short+=("${argument:1}")
    fi
}

project_find() (
    local messages status=0
    local cycle='^find: (File system loop detected;|.*: Too many levels of symbolic links$)'
    local parent=$root source alias_path
    local -a aliases=()

    # Explicit scans and stdin may still use an old checkout path. During
    # discovery, visit the physical checkout once through its current path.
    while [[ $parent != / ]]; do
        source=$parent/src
        if [[ -f $source/.root-checkout-aliases ]]; then
            while IFS= read -r alias_path; do
                [[ $alias_path =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || continue
                alias_path=$source/$alias_path
                if [[ $alias_path != "$root" && -L $alias_path ]]; then
                    aliases+=(-path "$alias_path" -prune -o)
                fi
            done < "$source/.root-checkout-aliases"
            break
        fi
        parent=${parent%/*}
        parent=${parent:-/}
    done

    messages=$(mktemp) || exit
    trap 'unlink -- "$messages"' EXIT
    LC_ALL=C find "$follow" "$root" "${aliases[@]}" "$@" 2>"$messages" || status=$?

    # find already cuts off symlink cycles. Keep other traversal errors visible.
    if ((status == 1)) && [[ -s $messages ]] &&
        ! grep -Eqv "$cycle" "$messages"; then
        exit 0
    fi
    grep -Ev "$cycle" "$messages" >&2 || :
    exit "$status"
)

project_exclude_pattern() {
    local status=0
    grep -zPv -e "$1" || status=$?
    # A filter that leaves no directories is successful.
    ((status == 1)) || return "$status"
}

project_filter_paths() {
    case $# in
        0) cat ;;
        1) project_exclude_pattern "$1" ;;
        # GNU grep -P accepts one pattern, so apply each exclusion in turn.
        *) project_exclude_pattern "$1" | project_filter_paths "${@:2}" ;;
    esac
}

project_read_paths() {
    local dir status=0
    while IFS= read -r dir || [[ -n $dir ]]; do
        [[ -n $dir ]] || continue
        realpath -zms -- "$dir" || status=$?
    done
    return "$status"
}

project_visit_paths() {
    local dir status=0
    while IFS= read -r -d '' dir; do
        [[ $follow == -P && -L $dir ]] && continue
        visit "$dir" "$@" <&3 || status=$?
    done
    return "$status"
}

project_invalid_path() {
    if $from_stdin; then
        if $verbose; then printf '%s\n' "$1"; fi
        return 0
    fi
    printf '%s\n' "$1" >&2
    return 1
}

project_print_args() {
    printf '%q' "$1"
    shift
    if (($#)); then printf ' %q' "$@"; fi
}

project_scan() {
    local root pattern from_stdin=false
    [[ -d $directory ]] || die "not a directory: $directory"
    root=$(realpath -ms -- "$directory") || return 2

    # Catch malformed regexes before any command runs.
    for pattern in "${excludes[@]}"; do
        project_exclude_pattern "$pattern" </dev/null || return "$?"
    done

    # /dev/null means discovery, while an empty pipe selects no directories.
    if [[ ! -t 0 && ! /dev/stdin -ef /dev/null ]]; then
        from_stdin=true
        { project_read_paths | project_filter_paths "${excludes[@]}" | project_visit_paths "$@"; } 3</dev/null
    else
        { discover | project_filter_paths "${excludes[@]}" | project_visit_paths "$@"; } 3<&0
    fi
}
