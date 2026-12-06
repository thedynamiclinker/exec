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
    local current=$1 base=$2 prefix=$3 exclusion=$4 path trim= match suffix=/ CDPATH=
    _makes_unquote "$current"
    [[ $current != '~/'* ]] || path="~/${path#"$HOME"/}"
    if [[ $COMP_WORDBREAKS == *:* && $path == *:* ]]; then
        trim=${path%:*}:
        prefix=
    fi
    if [[ $exclusion && $path != */* ]]; then
        # A slash would turn a basename exclusion into a path exclusion.
        suffix=
        compopt +o bashdefault +o default +o filenames +o nospace 2>/dev/null || :
    else
        compopt +o bashdefault +o default -o filenames -o nospace 2>/dev/null || :
    fi
    while IFS= read -r match; do
        match=${match#"$trim"}
        [[ $suffix ]] || printf -v match '%q' "$match"
        COMPREPLY+=("$prefix$match$suffix")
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

_makes_complete_option_value() {
    local option=$1 value=$2 base=$3 prefix=$4
    case $option in
        -C|--directory) _makes_complete_dirs "$value" . "$prefix" "" ;;
        -x|--exclude) _makes_complete_dirs "$value" "$base" "$prefix" 1 ;;
        -i|--if) _makes_complete_targets "$base" "$value" "$prefix" "" ;;
    esac
}

_makes_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]} cword=$COMP_CWORD
    local words=("${COMP_WORDS[@]}")
    local flags='-l --list -C --directory -L --follow -x --exclude -i --if -h --help --'
    local base=. pending= options=1 prefix= i word path value builtin_tab=
    local short_with_value='^(-[lLh]*)([Cxi])(.*)$'
    local short_switches='^-[lLh]+$'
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
            --list|--follow|--exclude=*|--if=*) ;;
            --directory|--exclude|--if) pending=$word ;;
            --directory=*) _makes_unquote "${word#*=}"; base=$path ;;
            --help) return 0 ;;
            --) options=; ((i++)); break ;;
            *)
                if [[ $word =~ $short_with_value ]]; then
                    [[ ${BASH_REMATCH[1]} != *h* ]] || return 0
                    pending=-${BASH_REMATCH[2]}
                    value=${BASH_REMATCH[3]}
                    if [[ $value ]]; then
                        if [[ $pending == -C ]]; then
                            _makes_unquote "$value"
                            base=$path
                        fi
                        pending=
                    fi
                elif [[ $word =~ $short_switches ]]; then
                    [[ $word != *h* ]] || return 0
                else
                    break
                fi
                ;;
        esac
    done
    if [[ $pending ]]; then
        value=$cur
        [[ $pending != --* ]] || value=${value#=}
        _makes_complete_option_value "$pending" "$value" "$base" ""
        return
    fi
    if ((i == cword)) && [[ $options ]]; then
        if [[ $cur =~ $short_with_value ]]; then
            [[ ${BASH_REMATCH[1]} != *h* ]] || return 0
            prefix=${BASH_REMATCH[1]}${BASH_REMATCH[2]}
            _makes_complete_option_value "-${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "$base" "$prefix"
            return
        fi
        if [[ $cur =~ $short_switches ]]; then
            COMPREPLY=("$cur")
            return
        fi
        case $cur in
            --directory=*|--exclude=*|--if=*)
                [[ $COMP_WORDBREAKS == *=* ]] || prefix=${cur%%=*}=
                _makes_complete_option_value "${cur%%=*}" "${cur#*=}" "$base" "$prefix"
                return ;;
            -*) mapfile -t COMPREPLY < <(compgen -W "$flags" -- "$cur"); return ;;
        esac
        builtin_tab=1
    fi
    _makes_complete_targets "$base" "$cur" "" "$builtin_tab"
}

complete -o bashdefault -o default -F _makes_complete makes
