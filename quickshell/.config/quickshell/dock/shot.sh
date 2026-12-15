#!/bin/sh

log_dir="${XDG_STATE_HOME:-$HOME/.local/state}"
mkdir -p "$log_dir"
exec >> "$log_dir/shot.log" 2>&1

echo ""
echo "===== Screenshot: $(date) (mode: $1) ====="

case "$1" in
    window) set -- -m window ;;
    region) set -- -m region ;;
    output) set -- -m output -m active ;;
    *) echo "Invalid screenshot mode: $1"; exit 1 ;;
esac

sleep 0.35

hdr=$(mktemp) || exit 1
trap 'rm -f "$hdr"' EXIT

hyprshot "$@" --raw | {
    head -c 8 > "$hdr"
    if [ -s "$hdr" ]; then
        { cat "$hdr"; cat; } | satty --filename - --copy-command wl-copy --early-exit
        echo "Satty exit code: $?"
    else
        echo "Selection cancelled, nothing captured."
    fi
}
