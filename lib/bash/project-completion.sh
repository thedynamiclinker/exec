# Shared completion for options that select projects before passing arguments on.
_project_completion_unquote() {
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

_project_completion_dirs() {
    local current=$1 base=$2 prefix=$3 exclusion=$4 path trim= match suffix=/ CDPATH=
    local literal='^[[:alnum:]_ /-]*$'
    _project_completion_unquote "$current"
    [[ $current != '~/'* ]] || path="~/${path#"$HOME"/}"
    if [[ $COMP_WORDBREAKS == *:* && $path == *:* ]]; then
        trim=${path%:*}:
        prefix=
    fi
    if [[ $exclusion ]]; then
        # Offer literal regex fragments without extending a typed pattern.
        suffix=
        compopt +o bashdefault +o default +o filenames +o nospace 2>/dev/null || :
        [[ $path =~ $literal ]] || return 0
    else
        compopt +o bashdefault +o default -o filenames -o nospace 2>/dev/null || :
    fi
    while IFS= read -r match; do
        match=${match#"$trim"}
        if [[ $exclusion ]]; then
            [[ $match =~ $literal ]] || continue
            printf -v match '%q' "$match"
        fi
        COMPREPLY+=("$prefix$match$suffix")
    done < <(builtin cd -- "$base" 2>/dev/null && compgen -d -- "$path")
}

_project_completion_value() {
    local option=$1 value=$2 root=$3 prefix=$4 complete_target=$5
    case $option in
        -C|--directory) _project_completion_dirs "$value" . "$prefix" "" ;;
        -x|--exclude) _project_completion_dirs "$value" "$root" "$prefix" 1 ;;
        -i|--if) "$complete_target" "$root" "$value" "$prefix" "" ;;
    esac
}

_project_complete() {
    local complete_args=$1 complete_target=$2 short_flags=$3 short_values=$4
    local long_flags="--list --physical --verbose --dry-run --help $5"
    local long_values='--directory --exclude'
    [[ ! $complete_target ]] || long_values+=' --if'
    local short_with_value="^(-[$short_flags]*)([$short_values])(.*)$"
    local short_switches="^-[$short_flags]+$"
    local cur=${COMP_WORDS[COMP_CWORD]} prev cword=$COMP_CWORD
    local words=("${COMP_WORDS[@]}")
    local base=. pending= options=1 prefix= i word path value
    local flags="$long_flags $long_values --" shorts=$short_flags$short_values
    COMPREPLY=()
    if declare -F _get_comp_words_by_ref >/dev/null; then
        _get_comp_words_by_ref -n =: cur prev words cword
    fi
    for ((i=1; i<cword; i++)); do
        word=${words[i]}
        if [[ $pending ]]; then
            [[ $word != = || $pending != --* ]] || continue
            if [[ $pending == -C || $pending == --directory ]]; then
                _project_completion_unquote "$word"
                base=$path
            fi
            pending=
        elif [[ $word == --help ]]; then
            return 0
        elif [[ $word == -- ]]; then
            options=
            ((i++))
            break
        elif [[ " $long_flags " == *" $word "* || $word =~ $short_switches ]]; then
            if [[ $word != --* && $word == *h* ]]; then
                return 0
            fi
        elif [[ " $long_values " == *" ${word%%=*} "* ]]; then
            if [[ $word == *=* ]]; then
                if [[ $word == --directory=* ]]; then
                    _project_completion_unquote "${word#*=}"
                    base=$path
                fi
            else
                pending=$word
            fi
        elif [[ $word =~ $short_with_value ]]; then
            [[ ${BASH_REMATCH[1]} != *h* ]] || return 0
            pending=-${BASH_REMATCH[2]}
            value=${BASH_REMATCH[3]}
            if [[ $value ]]; then
                if [[ $pending == -C ]]; then
                    _project_completion_unquote "$value"
                    base=$path
                fi
                pending=
            fi
        else
            break
        fi
    done
    if [[ $pending ]]; then
        value=$cur
        [[ $pending != --* ]] || value=${value#=}
        _project_completion_value "$pending" "$value" "$base" "" "$complete_target"
        return 0
    fi
    if ((i == cword)) && [[ $options ]]; then
        if [[ $cur =~ $short_with_value ]]; then
            [[ ${BASH_REMATCH[1]} != *h* ]] || return 0
            prefix=${BASH_REMATCH[1]}${BASH_REMATCH[2]}
            _project_completion_value "-${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "$base" "$prefix" "$complete_target"
            return 0
        fi
        if [[ $cur =~ $short_switches ]]; then
            COMPREPLY=("$cur")
            return 0
        fi
        if [[ $cur == --*=* && " $long_values " == *" ${cur%%=*} "* ]]; then
            [[ $COMP_WORDBREAKS == *=* ]] || prefix=${cur%%=*}=
            _project_completion_value "${cur%%=*}" "${cur#*=}" "$base" "$prefix" "$complete_target"
            return 0
        fi
        if [[ $cur == -* ]]; then
            for ((word=0; word<${#shorts}; word++)); do
                flags+=" -${shorts:word:1}"
            done
            mapfile -t COMPREPLY < <(compgen -W "$flags" -- "$cur")
            if (("${#COMPREPLY[@]}")); then return 0; fi
        fi
    fi
    "$complete_args" "$base" "$i" "$options"
}
