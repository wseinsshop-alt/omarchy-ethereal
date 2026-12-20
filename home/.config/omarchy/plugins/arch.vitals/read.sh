#!/bin/bash
cpu=-
for d in /sys/class/hwmon/hwmon*; do
  [[ $(<"$d/name") == k10temp ]] || continue
  for l in "$d"/temp*_label; do
    [[ $(<"$l") == Tctl ]] || continue
    read -r raw < "${l%_label}_input" && cpu=$(((raw+500)/1000))
    break
  done
  break
done
gpu=$(timeout 3 nvidia-smi -i 0 --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null)
[[ $gpu =~ ^[0-9]+([.][0-9]+)?$ ]] || gpu=-
LC_ALL=C awk -v cpu="$cpu" -v gpu="$gpu" '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{if(t&&a) printf "%s %s %.0f %.1f %.1f\n",cpu,gpu,(t-a)*100/t,(t-a)/1048576,t/1048576}' /proc/meminfo
