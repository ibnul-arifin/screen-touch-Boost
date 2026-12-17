#!/system/bin/sh
TBD=/data/adb/touchboost
ST=$TBD/state

rm -f $ST/crun $ST/run 2>/dev/null
[ -f $ST/pid ] && kill $(cat $ST/pid) 2>/dev/null
for p in $(ps -A -o pid,args 2>/dev/null | grep 'touchboost_universal_mtk/service.sh' | grep -v grep | awk '{print $1}'); do
  case "$p" in ''|*[!0-9]*) continue;; esac
  [ "$p" = "$$" ] && continue
  kill -9 "$p" 2>/dev/null
done
sleep 1
[ -f $ST/pid ] && kill -9 $(cat $ST/pid) 2>/dev/null

for f in $ST/orig.*; do
  [ -f "$f" ] || continue
  n=${f##*.}
  p=/sys/devices/system/cpu/cpufreq/policy$n
  [ -w $p/scaling_min_freq ] && cat "$f" > $p/scaling_min_freq 2>/dev/null
done
for f in $ST/up_rate.* $ST/down_rate.*; do
  [ -f "$f" ] || continue
  read -r p a < "$f"
  case "$f" in
    */up_rate.*) [ -w $p/schedutil/up_rate_limit_us ] && echo "$a" > $p/schedutil/up_rate_limit_us 2>/dev/null;;
    */down_rate.*) [ -w $p/schedutil/down_rate_limit_us ] && echo "$a" > $p/schedutil/down_rate_limit_us 2>/dev/null;;
  esac
done
for f in $ST/uclamp.*; do
  [ -f "$f" ] || continue
  read -r c o < "$f"
  [ -w "$c/cpu.uclamp.min" ] && echo "$o" > "$c/cpu.uclamp.min" 2>/dev/null
done
if [ -f $ST/gpu_orig ]; then
  read -r g o < $ST/gpu_orig
  [ -w "$g/min_freq" ] && echo "$o" > "$g/min_freq" 2>/dev/null
fi

RP=""
for c in resetprop /data/adb/ksu/bin/resetprop /data/adb/magisk/resetprop; do
  if command -v "$c" >/dev/null 2>&1; then RP=$c; break; fi
done
if [ -n "$RP" ] && [ -d $ST/porig ]; then
  for f in $ST/porig/*; do
    [ -f "$f" ] || continue
    p=${f##*/}
    [ -n "$p" ] || continue
    v=$(cat "$f" 2>/dev/null)
    if [ -n "$v" ]; then
      "$RP" -n "$p" "$v" 2>/dev/null || "$RP" "$p" "$v" 2>/dev/null
    else
      "$RP" -d "$p" 2>/dev/null || "$RP" -n -d "$p" 2>/dev/null
    fi
  done
fi

[ -e /sys/kernel/ged/hal/dcs_mode ] && echo 0 > /sys/kernel/ged/hal/dcs_mode 2>/dev/null

rm -f /data/local/tmp/comatoze.prop 2>/dev/null
rm -rf $TBD

exit 0
