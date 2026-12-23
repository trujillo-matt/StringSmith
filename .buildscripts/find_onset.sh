#!/bin/bash
FF=/opt/homebrew/bin/ffmpeg
F="/Users/matt.truj/Downloads/The Runarounds - Funny How The Universe Works (Live Performance Video) - 01.mp3"
for t in $(seq 0 1 30); do
  V=$("$FF" -ss "$t" -t 1 -i "$F" -af volumedetect -f null - 2>&1 | grep mean_volume | awk '{print $5}')
  echo "t=${t}s mean_volume=${V}dB"
done
