#!/usr/bin/env bash

source ps1.sh
source colors.sh

userprompt() {
    export PS1="$(echo "$PS1" | sed 's@\\u@user@')";
}

USERprompt() {
    export PS1="$(echo "$PS1" | sed 's@user@\\u@')";
}

builtin unalias c 2>/dev/null || :
c() {
    case ${1-} in
        '') cd; return ;;
        -|..) cd "$1"; return ;;
    esac

    local path
    path=$(p "$1") || return
    path=$(realpath -- "$path") || return
    pushd -- "$path" >/dev/null || return
    clip_prompt_if_its_super_long
}

p() {
    local name=${1-} key suffix= path
    [[ $name == '~' || $name == '~/'* ]] && name="$HOME${name:1}"

    case $name in
        ''|-|/*|.|..|./*|../*) ;;
        *)
            # Try the longest shortcut, then each parent of it.
            key=${name%/}
            while [[ -n $key ]]; do
                path=${dirs[$key]-}
                if [[ -n $path ]]; then
                    [[ $path == '~' || $path == '~/'* ]] && path="$HOME${path:1}"
                    [[ -z $suffix ]] || path="${path%/}$suffix"
                    if [[ -d $path ]]; then
                        printf '%s\n' "$path"
                        return
                    fi
                    printf "The path doesn't exist: %s\n" "$path" >&2
                    return 1
                fi
                [[ $key == */* ]] || break
                suffix="/${key##*/}$suffix"
                key=${key%/*}
            done

            # Bash searches the parents in a subshell, then tries the local path.
            local IFS=:
            local CDPATH="${cdpath[*]}"
            if path=$(builtin cd -P -- "$name" >/dev/null 2>&1 && builtin pwd -P); then
                printf '%s\n' "$path"
                return
            fi
            ;;
    esac

    if [[ -d $name ]]; then
        printf '%s\n' "$name"
        return
    fi

    printf 'p: %s: no such directory\n' "${1-}" >&2
    return 2
}

o() {
    local path
    if [[ -f ${1:-} ]]; then
        path="$1"
    else
        path=$(p "${1:-}") || return
    fi
    xdg-open "$path"
}

with() {
    # Create a symlink in the current directory to a resolved destination.
    local path
    path=$(p "${1:-}") || return
    ln -s -- "$path" .
}

ensure_in() {
    local path
    path=$(p "${1:-}") || return
    path=$(realpath -- "$path") || return
    [[ $PWD -ef $path ]] && return 0
    pushd -- "$path" >/dev/null || return
    clip_prompt_if_its_super_long
}

push() {
    local path dir
    path=$(p "${1:-}") || return
    pushd "$path" >/dev/null || return
    dir="$(basename "$PWD")"
    printf "${whi}...${red}(${blu}${dir}${whi}${end}\n" >&2
}
pop() {
    dir="$(basename "$PWD")"
    popd >/dev/null
    printf "${whi}...${blu}${dir}${red})${end}\n\n" >&2
}


# bash completions

_dir_completion_word() {
    # Decode a partially quoted word without evaluating shell expansions.
    local raw=$1 quote= char next i
    REPLY=
    for ((i = 0; i < ${#raw}; i++)); do
        char=${raw:i:1}
        next=${raw:i+1:1}
        if [[ $char == "$quote" ]]; then
            quote=
        elif [[ ! $quote && $char == [\'\"] ]]; then
            quote=$char
        elif [[ $char == '\' && -n $next && $quote != "'" &&
                ( ! $quote || $next == ['\"$'] || $next == $'\x60' ) ]]; then
            REPLY+=$next
            ((i += 1))
        else
            REPLY+=$char
        fi
    done
}

_complete_dirs() {
    local REPLY word prefix= leaf key parent path
    local -a parents=(.)
    local -A seen=()
    COMPREPLY=()
    (( COMP_CWORD == 1 )) || return 0

    _dir_completion_word "${COMP_WORDS[COMP_CWORD]-}"
    word=$REPLY
    if [[ -n $word && $word != */ && ( $1 != o || ! -f $word ) ]] &&
        p "$word" >/dev/null 2>&1; then
        COMPREPLY=("$word/")
        return 0
    fi

    leaf=${word##*/}
    if [[ $word == */* ]]; then
        prefix=${word%/*}/
        parents=()
        if parent=$(p "$prefix" 2>/dev/null); then
            parents=("$parent")
        fi
    elif [[ -n $word ]]; then
        parents+=("${cdpath[@]}")
    fi

    for key in "${!dirs[@]}"; do
        [[ $key == "$word"* ]] || continue
        seen[$key]=1
        path=${dirs[$key]}
        [[ $path == '~' || $path == '~/'* ]] && path="$HOME${path:1}"
        [[ ! -d $path ]] || COMPREPLY+=("$key/")
    done

    while IFS= read -r path; do
        key=$prefix${path##*/}
        [[ ${seen[$key]+x} ]] && continue
        seen[$key]=1
        COMPREPLY+=("$key/")
    done < <(
        for parent in "${parents[@]}"; do
            compgen -d -- "${parent%/}/$leaf"
        done
    )

    if [[ $1 == o ]]; then
        while IFS= read -r path; do
            [[ ! -f $path ]] || COMPREPLY+=("$path")
        done < <(compgen -f -- "$word")
    fi
}

complete -o dirnames -o filenames -o nospace -F _complete_dirs c p with push ensure_in
complete -o default -o filenames -o nospace -F _complete_dirs o
