# Complete gits' options before handing off to the normal Git completer.
_gits_completion_path_word() {
    if declare -F __git_dequote >/dev/null; then
        __git_dequote "$1"
    else
        dequoted_word=${1#\"}
        dequoted_word=${dequoted_word%\"}
        dequoted_word=${dequoted_word//\\ / }
    fi
    [[ $1 != '~/'* ]] || dequoted_word=$HOME/${dequoted_word#\~/}
}

_gits_complete_directories() {
    local current=$1 base=$2 prefix=${3-} path trim= dequoted_word CDPATH=
    _gits_completion_path_word "$current"
    if [[ $current == '~/'* ]]; then
        # compgen preserves a typed tilde so Readline can keep it in the command.
        dequoted_word="~/${dequoted_word#"$HOME"/}"
    fi
    if [[ $COMP_WORDBREAKS == *:* && $dequoted_word == *:* ]]; then
        trim=${dequoted_word%:*}:
        prefix=
    fi
    compopt +o bashdefault +o default -o filenames -o nospace 2>/dev/null || :
    while IFS= read -r path; do
        COMPREPLY+=("$prefix${path#"$trim"}/")
    done < <(builtin cd -- "$base" 2>/dev/null && compgen -d -- "$dequoted_word")
    return 0
}

_gits_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]} prev cword=$COMP_CWORD
    local words=("${COMP_WORDS[@]}") git_args=()
    local base=. listing= pending= options=1 i word dequoted_word
    local flags='-l --list -r --red -g --green -d --dirty -c --changed -C --directory -x --exclude -L --follow -h --help --'
    COMPREPLY=()
    if declare -F _get_comp_words_by_ref >/dev/null; then
        _get_comp_words_by_ref -n =: cur prev words cword
    fi
    for ((i=1; i<cword; i++)); do
        word=${words[i]}
        if [[ $pending ]]; then
            # Without Git's word helper, Bash may pass a separate '=' token.
            [[ $word != = || $pending != --* ]] || continue
            if [[ $pending == -C || $pending == --directory ]]; then
                _gits_completion_path_word "$word"
                base=$dequoted_word
            fi
            pending=
            continue
        fi
        case $word in
            -l|--list|-r|--red|-g|--green|-d|--dirty) listing=1 ;;
            -c|--changed|-L|--follow|--exclude=*) ;;
            -C|--directory|-x|--exclude) pending=$word ;;
            --directory=*)
                _gits_completion_path_word "${word#*=}"
                base=$dequoted_word
                ;;
            -h|--help) return 0 ;;
            --) options=; ((i++)); break ;;
            *) break ;;
        esac
    done

    case $pending in
        -C|--directory) _gits_complete_directories "${cur#=}" .; return ;;
        -x|--exclude) _gits_complete_directories "${cur#=}" "$base"; return ;;
    esac
    if ((i == cword)) && [[ $options ]]; then
        local prefix=
        case $cur in
            --directory=*|--exclude=*)
                [[ $COMP_WORDBREAKS == *=* ]] || prefix=${cur%%=*}=
                [[ $cur == --exclude=* ]] || base=.
                _gits_complete_directories "${cur#*=}" "$base" "$prefix"
                return
                ;;
            -*)
                mapfile -t COMPREPLY < <(compgen -W "$flags" -- "$cur")
                return
                ;;
        esac
    fi

    if [[ $listing ]]; then
        ((i < cword)) || _gits_complete_directories "$cur" .
        return 0
    fi
    [[ $base == . ]] || git_args=(-C "$base")
    if declare -F __git_main >/dev/null; then
        words=(git "${git_args[@]}" "${words[@]:i}")
        cword=$((cword - i + ${#git_args[@]} + 1))
        prev=${words[cword-1]}
        compopt -o nospace 2>/dev/null || :
        __git_main
    elif ((i == cword)); then
        mapfile -t COMPREPLY < <(compgen -W "$(git "${git_args[@]}" --list-cmds=list-mainporcelain,others,alias)" -- "$cur")
    fi
    return 0
}

complete -o bashdefault -o default -F _gits_complete gits
