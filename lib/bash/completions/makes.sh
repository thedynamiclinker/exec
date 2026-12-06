# Complete targets from the selected Makefile without running make.
source "$(dirname -- "${BASH_SOURCE[0]}")/../project-completion.sh"

_makes_complete_targets() {
    local base=$1 current=$2 prefix=$3 builtins=$4 file target
    if [[ $builtins ]]; then
        for target in make tab; do
            [[ $target == "$current"* ]] && COMPREPLY+=("$target")
        done
    fi
    for file in "$base"/GNUmakefile "$base"/makefile "$base"/Makefile; do
        [[ -f $file && -r $file ]] || continue
        while IFS= read -r target; do
            [[ $target == "$current"* ]] || continue
            [[ ! $builtins || ( $target != make && $target != tab ) ]] || continue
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

_makes_complete_args() {
    local base=$1 index=$2 options=$3 builtins=
    if ((index == cword)) && [[ $options ]]; then
        builtins=1
    fi
    _makes_complete_targets "$base" "$cur" "" "$builtins"
}

_makes_complete() {
    _project_complete _makes_complete_args _makes_complete_targets lPvnh Cxi "--open"
}

complete -o bashdefault -o default -F _makes_complete makes
