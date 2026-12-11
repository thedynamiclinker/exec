# Complete project options before handing off to the normal Git completer.
source "$(dirname -- "${BASH_SOURCE[0]}")/../project-completion.sh"

_gits_complete_args() {
    local base=$1 index=$2 git_args=()
    [[ $base == . ]] || git_args=(-C "$base")
    if declare -F __git_main >/dev/null; then
        words=(git "${git_args[@]}" "${words[@]:index}")
        cword=$((cword - index + ${#git_args[@]} + 1))
        prev=${words[cword-1]}
        compopt -o nospace 2>/dev/null || :
        __git_main
    elif ((index == cword)); then
        mapfile -t COMPREPLY < <(compgen -W "$(git "${git_args[@]}" --list-cmds=list-mainporcelain,others,alias)" -- "$cur")
    fi
    return 0
}

_gits_complete() {
    _project_complete _gits_complete_args "" lPrgdcaupwvnh Cx \
        '--red --green --dirty --changed --ahead --unpushed --pushed --worktrees'
}

complete -o bashdefault -o default -F _gits_complete gits
