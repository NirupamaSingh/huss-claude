#!/bin/bash
# Downloads the huss huss clip for your own use and trims it to the chant.
# Needs yt-dlp and ffmpeg: brew install yt-dlp ffmpeg
# Usage: ./get-sound.sh [youtube-url] [start-seconds] [end-seconds]
set -euo pipefail
URL="${1:-https://www.youtube.com/watch?v=cQ43lBq5F2M}"
FROM="${2:-2.05}"
TO="${3:-3.75}"
DIR="$HOME/.claude/huss"
for t in yt-dlp ffmpeg; do command -v $t >/dev/null || { echo "Needs $t: brew install yt-dlp ffmpeg"; exit 1; }; done
mkdir -p "$DIR"
tmp="$(mktemp -d)"
yt-dlp -q -x --audio-format mp3 -o "$tmp/full.%(ext)s" "$URL"
len=$(echo "$TO - $FROM" | bc)
ffmpeg -v error -y -ss "$FROM" -to "$TO" -i "$tmp/full.mp3" \
  -af "afade=t=in:d=0.03,afade=t=out:st=$(echo "$len - 0.05" | bc):d=0.05" "$DIR/huss.mp3"
rm -rf "$tmp"
echo "Saved $DIR/huss.mp3. Test it: $DIR/huss.sh start"
