#!/bin/sh
# Measure a running instance over a short idle sampling window.
set -eu
pid=${1:-$(pgrep -x gom | head -1)}
test -n "$pid" || { echo "Launch gom first" >&2;exit 1; }
case "$pid" in *[!0-9]*) exit 2;; esac
for i in 1 2 3 4 5; do
    ps -p "$pid" -o %cpu=,rss=
    sleep 2
done | awk '{cpu+=$1;rss+=$2} END {if(NR!=5)exit 1;printf "CPU %.2f%% · RSS %.1f MiB (5 samples)\n",cpu/NR,rss/NR/1024}'
