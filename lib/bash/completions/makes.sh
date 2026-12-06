# Complete targets from the selected Makefile without running make.
_makes_unquote() {
    local -a REPLY
    if declare -F _comp_dequote >/dev/null && _comp_dequote "$1"; then
        path=${REPLY[0]}
    else
        path=${1#\"}
        path=${path%\"}
        path=${path//\\ / }
        [[ $path != '~/'* ]] || path=$HOME/${path#\~/}
    fi
}

_makes_complete_dirs() {
    local current=$1 base=$2 prefix=$3 path trim= match CDPATH=
    _makes_unquote "$current"
    [[ $current != '~/'* ]] || path="~/${path#"$HOME"/}"
    if [[ $COMP_WORDBREAKS == *:* && $path == *:* ]]; then
        trim=${path%:*}:
        prefix=
    fi
    compopt +o bashdefault +o default -o filenames -o nospace 2>/dev/null || :
    while IFS= read -r match; do
        COMPREPLY+=("$prefix${match#"$trim"}/")
    done < <(builtin cd -- "$base" 2>/dev/null && compgen -d -- "$path")
}

_makes_complete_targets() {
    local base=$1 current=$2 prefix=$3 builtin_tab=$4 file target
    if [[ $builtin_tab && tab == "$current"* ]]; then
        COMPREPLY+=(tab)
    fi
    for file in "$base"/GNUmakefile "$base"/makefile "$base"/Makefile; do
        [[ -f $file && -r $file ]] || continue
        while IFS= read -r target; do
            [[ $target == "$current"* && ( $target != tab || ! $builtin_tab ) ]] || continue
            COMPREPLY+=("$prefix$target")
        done < <(awk '
            /^\t/ { next }
            {
                sub(/[[:space:]]*#.*/, "")
                sub(/^[[:space:]]*/, "")
                if (!match($0, /:/) || substr($0, RSTART + 1) ~ /^:*=/)
                    next
                targets = substr($0, 1, RSTART - 1)
                if (targets == ".PHONY") {
                    targets = substr($0, RSTART + 1)
                    sub(/^[[:space:]]*/, "", targets)
                }
                if (targets ~ /[=$%]/ || targets ~ /^(include|-include|sinclude)[[:space:]]/)
                    next
                count = split(targets, names, /[[:space:]]+/)
                for (i = 1; i <= count; i++) {
                    target = names[i]
                    if (target ~ /^[[:alnum:]_][[:alnum:]_+./-]*$/ && !seen[target]++)
                        print target
                }
            }
        ' "$file")
        break
    done
}

_makes_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]} cword=$COMP_CWORD
    local words=("${COMP_WORDS[@]}")
    local flags='-l --list -C --directory -L --follow -x --exclude -i --if -h --help --'
    local base=. pending= options=1 prefix= i word path builtin_tab=
    COMPREPLY=()
    if declare -F _get_comp_words_by_ref >/dev/null; then
        _get_comp_words_by_ref -n =: cur words cword
    fi
    for ((i=1; i<cword; i++)); do
        word=${words[i]}
        if [[ $pending ]]; then
            [[ $word != = || $pending != --* ]] || continue
            if [[ $pending == -C || $pending == --directory ]]; then
                _makes_unquote "$word"
                base=$path
            fi
            pending=
            continue
        fi
        case $word in
            -l|--list|-L|--follow|--exclude=*|--if=*) ;;
            -C|--directory|-x|--exclude|-i|--if) pending=$word ;;
            --directory=*) _makes_unquote "${word#*=}"; base=$path ;;
            -h|--help) return 0 ;;
            --) options=; ((i++)); break ;;
            *) break ;;
        esac
    done
    case $pending in
        -C|--directory) _makes_complete_dirs "${cur#=}" . ""; return ;;
        -x|--exclude) _makes_complete_dirs "${cur#=}" "$base" ""; return ;;
        -i|--if) _makes_complete_targets "$base" "${cur#=}" "" ""; return ;;
    esac
    if ((i == cword)) && [[ $options ]]; then
        case $cur in
            --directory=*|--exclude=*|--if=*)
                [[ $COMP_WORDBREAKS == *=* ]] || prefix=${cur%%=*}=
                case $cur in
                    --directory=*) _makes_complete_dirs "${cur#*=}" . "$prefix" ;;
                    --exclude=*) _makes_complete_dirs "${cur#*=}" "$base" "$prefix" ;;
                    --if=*) _makes_complete_targets "$base" "${cur#*=}" "$prefix" "" ;;
                esac
                return ;;
            -*) mapfile -t COMPREPLY < <(compgen -W "$flags" -- "$cur"); return ;;
        esac
        builtin_tab=1
    fi
    _makes_complete_targets "$base" "$cur" "" "$builtin_tab"
}

complete -o bashdefault -o default -F _makes_complete makes
