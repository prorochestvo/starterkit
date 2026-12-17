#!/bin/bash
# statusline-version: 2
# Formats one statusline field from the ccstatusline JSON (piped on stdin) for a
# custom-command widget. Fields marked "colored" bake 256-color ANSI into the
# output and require the widget to have preserveColors:true.
#   effort -> [HIGH]           (plain; widget applies a static color)
#   ctx    -> 15%              (colored: green->red by fullness)
#   cwd    -> .claude          (plain; widget applies a static color)
#             .claude > starterkit when the shell cwd left the session folder
#   git    -> branch / no git  (colored: white branch, gray when no repo)
#             branch of the session folder (workspace.project_dir)
# The session folder is project_dir. current_dir follows the last Bash `cd` and
# can stay in another repository for hours, so it is shown only as a suffix.
json=$(cat)
val() { printf '%s' "$json" | jq -r "$1" 2>/dev/null; }
R=$'\033[0m'

# green(low) -> red(high) ramp for a 0-100 fullness percent
fill_color() {
    local p=${1%.*}
    if   [ "$p" -ge 90 ]; then printf '\033[38;5;196m'   # red
    elif [ "$p" -ge 80 ]; then printf '\033[38;5;208m'   # orange
    elif [ "$p" -ge 70 ]; then printf '\033[38;5;214m'   # amber
    elif [ "$p" -ge 60 ]; then printf '\033[38;5;226m'   # yellow
    elif [ "$p" -ge 50 ]; then printf '\033[38;5;190m'   # chartreuse
    elif [ "$p" -ge 40 ]; then printf '\033[38;5;154m'   # yellow-green
    elif [ "$p" -ge 30 ]; then printf '\033[38;5;118m'   # light green
    else                       printf '\033[38;5;46m'    # green
    fi
}

case "$1" in
    effort)
        e=$(val '.effort.level // ""')
        [ -n "$e" ] && printf '[%s]' "$(printf '%s' "$e" | tr '[:lower:]' '[:upper:]')"
        ;;
    ctx)
        p=$(val '.context_window.used_percentage // 0')
        printf '%s%s%%%s' "$(fill_color "$p")" "$p" "$R"
        ;;
    cwd)
        p=$(val '.workspace.project_dir // .workspace.current_dir // .cwd // ""')
        d=$(val '.workspace.current_dir // .cwd // ""')
        [ -n "$p" ] && printf '%s' "${p##*/}"
        if [ -n "$d" ] && [ "$d" != "$p" ]; then printf ' > %s' "${d##*/}"; fi
        ;;
    git)
        d=$(val '.workspace.project_dir // .workspace.current_dir // .cwd // "."')
        b=$(git -C "$d" symbolic-ref --short HEAD 2>/dev/null)
        if [ -n "$b" ]; then
            printf '\033[38;5;255m%s%s' "$b" "$R"          # white branch
        else
            printf '\033[38;2;142;142;142mno git%s' "$R"   # dim label gray
        fi
        ;;
esac
