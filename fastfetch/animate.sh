#!/bin/bash

# -----------------------------------------------
# Animated fastfetch for Kitty + Hyprland
# Place this script anywhere and call it from
# your ~/.zshrc or ~/.bashrc instead of fastfetch
# -----------------------------------------------

GIF="$HOME/.config/fastfetch/giygas-cat.gif"
FRAMES_DIR="$HOME/.config/fastfetch/giygas-frames"
WIDTH=40    # adjust to taste
HEIGHT=20   # adjust to taste
DELAY=0.05  # seconds between frames

# ---- First run: extract frames ----
if [ ! -d "$FRAMES_DIR" ] || [ -z "$(ls -A $FRAMES_DIR 2>/dev/null)" ]; then
    mkdir -p "$FRAMES_DIR"
    echo "Extracting frames (first run only)..."
    total=$(identify "$GIF" 2>/dev/null | wc -l)
    for i in $(seq 0 10 $((total - 1))); do
        convert "${GIF}[$i]" "$FRAMES_DIR/frame_$(printf '%03d' $i).png" 2>/dev/null
    done
fi

# ---- Play animation ----
clear
for frame in "$FRAMES_DIR"/frame_*.png; do
    tput cup 0 0  # move cursor to top-left without clearing
    chafa --size="${WIDTH}x${HEIGHT}" --colors=256 "$frame"
    sleep "$DELAY"
done

# ---- Run fastfetch with static logo (last frame) ----
clear
fastfetch --logo "$FRAMES_DIR/frame_000.png" \
          --logo-type chafa \
          --logo-width "$WIDTH" \
          --logo-height "$HEIGHT"
