#!/usr/bin/env bash
# Makes a 4-core / 16 GB public runner look like the 2-core / 8 GB / 14 GB-disk runner a private repository gets.
# Each knob is best effort; boot.sh's preflight records what the machine looks like afterwards.
for c in 2 3; do echo 0 | sudo tee /sys/devices/system/cpu/cpu$c/online > /dev/null || echo "cpu$c stays online"; done
echo 4096 | sudo tee /proc/sys/vm/nr_hugepages > /dev/null   # reserves about 8 GB that nothing else can use
FREE=$(df --output=avail -BG / | tail -1 | tr -dc 0-9)
if [ "$FREE" -gt 16 ]; then sudo fallocate -l "$((FREE - 14))G" /fill.bin || echo "disk not filled"; fi
echo "after shrink: $(nproc) cores, $(free -m | awk '/Mem:/{print $7}') MB available, $(df -h / | awk 'NR==2{print $4}') disk free, hugepages $(cat /proc/sys/vm/nr_hugepages)"
