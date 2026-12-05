#!/usr/bin/env bash

add_to_path () {
    # taken from /etc/profile on archlinux
    case ":$PATH:" in
        # if $1 is in the PATH, do nothing
        *:"$1":*) ;;
        # otherwise, add it to the end of PATH, keeping things
        # syntactically correct in the case where PATH is unset
        *) PATH="${PATH:+$PATH:}$1";;
    esac
}

_remove_from_path () {
    [[ $# -eq 2 ]] || return 1
    local var=$1 dir=$2
    [[ ${!var+x} ]] || return 0
    local path=":${!var}:"

    # Keep separators around each match so only complete entries are removed.
    while [[ $path == *:"$dir":* ]]; do
        path=${path/":$dir:"/:}
    done
    path=${path#:}
    printf -v "$var" '%s' "${path%:}"
}

remove_from_path () {
    _remove_from_path PATH "$@"
}

add_to_man_path () {
    case ":${MANPATH:-}:" in
        *:"$1":*) ;;
        *)
            # The trailing colon includes man's default search path.
            if [[ -z ${MANPATH:-} ]]; then
                MANPATH="$1:"
            elif [[ $MANPATH == *: ]]; then
                MANPATH="${MANPATH}$1:"
            else
                MANPATH="${MANPATH}:$1:"
            fi
            ;;
    esac
}

remove_from_man_path () {
    _remove_from_path MANPATH "$@"
}

add_to_python_path () {
    case ":$PYTHONPATH:" in
        *:"$1":*) ;;
        *) PYTHONPATH="${PYTHONPATH:+$PYTHONPATH:}$1";;
    esac
}

remove_from_python_path () {
    _remove_from_path PYTHONPATH "$@"
}

add_to_ld_library_path () {
    case ":$LD_LIBRARY_PATH:" in
        *:"$1":*) ;;
        *) LD_LIBRARY_PATH="${LD_LIBRARY_PATH:+$LD_LIBRARY_PATH:}$1";;
    esac
}

remove_from_ld_library_path () {
    _remove_from_path LD_LIBRARY_PATH "$@"
}
