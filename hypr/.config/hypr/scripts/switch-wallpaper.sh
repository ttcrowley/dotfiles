#!/bin/bash
WALL="$1"
case "$WALL" in
    dark)  hyprctl hyprpaper wallpaper ",$HOME/Documentos/Wallpapers/saturn.jpg" ;;
    light) hyprctl hyprpaper wallpaper ",$HOME/Documentos/Wallpapers/wallhaven-skull.jpg" ;;
esac
