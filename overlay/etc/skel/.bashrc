
# ZAD shell defaults — keep them small and readable.
alias zad-accent='zad accent'
alias zad-wallpaper='zad wallpaper'
alias toolsofkali='zad extras security'

# One quiet, branded readout the first time a terminal opens in a session.
if [ -n "${PS1:-}" ] && [ -x /usr/local/bin/zad ] && [ -z "${ZAD_QUIET:-}" ]; then
    _zad_marker="${XDG_RUNTIME_DIR:-/tmp}/.zad-welcomed"
    if [ ! -e "$_zad_marker" ]; then
        /usr/local/bin/zad status 2>/dev/null || true
        : > "$_zad_marker" 2>/dev/null || true
    fi
    unset _zad_marker
fi
