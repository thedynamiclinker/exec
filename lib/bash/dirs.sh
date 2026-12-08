#!/usr/bin/env bash

source ps1.sh
source colors.sh

userprompt() {
    export PS1="$(echo "$PS1" | sed 's@\\u@user@')";
}

USERprompt() {
    export PS1="$(echo "$PS1" | sed 's@user@\\u@')";
}

dir_in_dirs() {
    local key="$1"
    local val="${dirs[$key]}"
    [[ -n "$val" ]]
}

dir_exists() {
    # returns true if dirs[$1] exists in the filesystem
    local key="$1"
    local val="${dirs[$key]}"
    [[ -d "$val" ]]
}

dir_exists_raw() {
    local key="$1"
    [[ -d "$key" ]]
}

dir_is_available() {
    local key="$1"
    local val="${dirs[$key]}"
    # need double bracket [[ ]] for the first one.
    [[ -n "$val" ]] && [[ -d "$val" ]]
}

builtin unalias c 2>/dev/null || :
c() {
    case ${1-} in
        '') cd; return ;;
        -|..) cd "$1"; return ;;
    esac

    local path
    # Resolve the shortcut through the dirs array.
    path=$(CDPATH= p "$1") || return
    path=$(realpath -- "$path") || return
    pushd -- "$path" >/dev/null || return
    clip_prompt_if_its_super_long
}

p() {
    local key="${1:-}" suffix= path= fallback="${1:-}"
    [[ $fallback == '~' || $fallback == '~/'* ]] && fallback="$HOME${fallback:1}"
    # Resolve CDPATH destinations without changing the caller's directory.
    if [[ -n ${CDPATH-} && -n $key && $key != - && ! -d $key ]] &&
        path=$(builtin cd -- "$key" >/dev/null 2>&1 && builtin pwd); then
        printf '%s\n' "$path"
        return
    fi

    # The longest matching key wins: an explicit exec/etc key can point
    # somewhere other than the etc directory beneath exec.
    while [[ -n $key ]]; do
        path="${dirs[$key]}"
        [[ -n $path ]] && break
        [[ $key == */* ]] || break
        suffix="/${key##*/}$suffix"
        key="${key%/*}"
    done

    if [[ -n $path ]]; then
        [[ -n $suffix ]] && path="${path%/}$suffix"
    elif [[ -d $fallback ]]; then
        path="$fallback"
    else
        echo "The key ${1:-} is not in the list of available dirs." >&2
        return 2
    fi

    [[ $path == '~' || $path == '~/'* ]] && path="$HOME${path:1}"
    if [[ ! -d $path ]]; then
        echo "The path doesn't exist: $path" >&2
        return 1
    fi
    printf '%s\n' "$path"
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
    # creates a symlink in the current directory to a directory in dirs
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

_bash_complete_using_dirs_array() {
    local word="${2-${COMP_WORDS[COMP_CWORD]}}" key parent path prefix leaf name i
    COMPREPLY=()
    if [[ ${1-} == c ]]; then
        local CDPATH=
    fi

    # $2 has its opening quote removed. Decode unquoted backslash escapes
    # without eval; ordinary filesystem paths use Bash's native completion.
    if [[ ${COMP_WORDS[COMP_CWORD]} != [\'\"]* ]]; then
        IFS= read word <<< "$word"
    fi

    if [[ -n $word && $word != */ && -n ${dirs[$word]} ]]; then
        COMPREPLY=("$word/")
    else
        for key in "${!dirs[@]}"; do
            [[ $key == "$word"* ]] && COMPREPLY+=("$key")
        done
        if [[ $word == */* ]]; then
            prefix="${word%/*}"
            leaf="${word##*/}"
            if parent=$(p "$prefix" 2>/dev/null) && [[ $parent != "$prefix" || $prefix == "$HOME" || $prefix == "$HOME/"* ]]; then
                for path in "${parent%/}/$leaf"*/; do
                    [[ -d $path ]] || continue
                    name="${path%/}"
                    key="$prefix/${name##*/}"
                    [[ -n ${dirs[$key]} ]] && continue
                    if [[ $key == "$HOME/"* ]]; then key="~${key#"$HOME"}"; fi
                    if [[ $key == "$word" ]]; then key+=/; fi
                    COMPREPLY+=("$key")
                done
            fi
        fi
    fi

    # The completer chooses when to add the slash. Readline should not infer
    # it from a local directory with the same spelling as a shortcut.
    if ((${#COMPREPLY[@]})); then
        compopt +o dirnames +o filenames 2>/dev/null || :
        if [[ ${COMP_WORDS[COMP_CWORD]} != [\'\"]* ]]; then
            for i in "${!COMPREPLY[@]}"; do
                name=${COMPREPLY[i]}
                if [[ $name == '~/'* ]]; then
                    printf -v name '%q' "${name:2}"
                    COMPREPLY[i]="~/$name"
                else
                    printf -v 'COMPREPLY[i]' '%q' "$name"
                fi
            done
        fi
    fi
}

if [[ -n ${BASH_VERSION:-} ]]; then
    complete -o dirnames -o filenames -o nospace -F _bash_complete_using_dirs_array \
        c o p with push ensure_in
fi
