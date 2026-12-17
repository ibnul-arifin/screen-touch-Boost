#!/system/bin/sh
: "${TBD:=/data/adb/touchboost}" "${PROC:=/proc}" "${SYS:=/sys}" "${DEV:=/dev}" "${BOOT_WAIT:=8}"
mkdir -p $TBD/state 2>/dev/null
ST=$TBD/state
[ -f $ST/pol ] || : > $ST/pol
LOG=$TBD/touchboost.log
[ -f $LOG ] && [ "$(wc -c < $LOG 2>/dev/null || echo 0)" -gt 204800 ] && : > $LOG
log() { echo "$(date +%T) $*" >> $LOG; }

RP=""
for c in resetprop /data/adb/ksu/bin/resetprop /data/adb/magisk/resetprop; do
  if command -v "$c" >/dev/null 2>&1; then RP=$c; break; fi
done
CLOG=1

RESAMPLING=0; IRQ_BIG=1; IRQ_PRIO=85; TP_PRIO=85; INPUT_PRIO=80
INPUT_BOOST=1; BOOST_PCT=65; BOOST_HOLD_MS=500; BOOST_ALL=1
EDGE_BOOST=1; EDGE_TOP_PCT=10; EDGE_BOTTOM_PCT=8; EDGE_BOOST_PCT=95; EDGE_HOLD_MS=1600; SIDE_EDGE_PCT=5
SWIPE_BOOST=1; SWIPE_PX=12; SWIPE_BOOST_PCT=85; SWIPE_HOLD_MS=1100
GPU_BOOST=1; GPU_BOOST_PCT=85; GPU_TOUCH_BOOST=1; GPU_TOUCH_PCT=65; GPU_NODE=""
GOV_TURBO=1; UP_RATE_US=0; DOWN_RATE_US=20000
UCLAMP_BOOST=1; UCLAMP_BOOST_VAL=768
LAUNCH_BOOST=1; LAUNCH_HOLD_MS=1800
BG_CPUSET=1; WAKEUP=1; TOUCH_NODES=1; UCLAMP_MIN=0; GOV=0; MINFREQ=0; GPU_LOCK=0
POLL_ON_MS=100; POLL_OFF_MS=500; TOUCH_MAX_MS=20000
COMATOZE_ENGINE=1; COMATOZE_PROPS=1; COMATOZE_MALI=1; COMATOZE_CPUSET=1; COMATOZE_GED=1; COMATOZE_DCS_CODE=1
COMATOZE_FPSGO=1; COMATOZE_UCLAMP=1; COMATOZE_SKIA=1; COMATOZE_GPU_AGING=1; COMATOZE_VSYNC=1
COMATOZE_HWC=1; COMATOZE_SF_RT=1; COMATOZE_SF_RT_PRIO=2; COMATOZE_SF_BINDER_RT=1
COMATOZE_ADPF=1; COMATOZE_PVR=1; COMATOZE_ROTATOR=1; COMATOZE_TOUCHBOOST=1
COMATOZE_TOUCH_TIMER_MS=180; COMATOZE_IDLE_TIMER_MS=180; COMATOZE_FPS=0
COMATOZE_VSYNC_POLL=60
[ -f $TBD/config.sh ] && . $TBD/config.sh
for v in IRQ_PRIO TP_PRIO INPUT_PRIO BOOST_PCT BOOST_HOLD_MS UCLAMP_MIN MINFREQ \
         EDGE_TOP_PCT EDGE_BOTTOM_PCT EDGE_BOOST_PCT EDGE_HOLD_MS SIDE_EDGE_PCT \
         SWIPE_PX SWIPE_BOOST_PCT SWIPE_HOLD_MS LAUNCH_HOLD_MS \
         GPU_BOOST_PCT GPU_TOUCH_PCT UP_RATE_US DOWN_RATE_US UCLAMP_BOOST_VAL \
         POLL_ON_MS POLL_OFF_MS TOUCH_MAX_MS \
         COMATOZE_DCS_CODE COMATOZE_SF_RT_PRIO COMATOZE_TOUCH_TIMER_MS COMATOZE_IDLE_TIMER_MS \
         COMATOZE_FPS COMATOZE_VSYNC_POLL; do
  eval "case \$$v in ''|*[!0-9]*) $v=0;; esac"
done
[ $BOOST_PCT -gt 100 ] && BOOST_PCT=100
[ $EDGE_BOOST_PCT -gt 100 ] && EDGE_BOOST_PCT=100
[ $SWIPE_BOOST_PCT -gt 100 ] && SWIPE_BOOST_PCT=100
[ $GPU_BOOST_PCT -gt 100 ] && GPU_BOOST_PCT=100
[ $GPU_TOUCH_PCT -gt 100 ] && GPU_TOUCH_PCT=100
[ $UCLAMP_BOOST_VAL -gt 1024 ] && UCLAMP_BOOST_VAL=1024
[ $SWIPE_PX -lt 1 ] && SWIPE_PX=12
[ $POLL_ON_MS -lt 20 ] && POLL_ON_MS=20
[ $POLL_OFF_MS -lt 100 ] && POLL_OFF_MS=100
[ $TOUCH_MAX_MS -lt 1000 ] && TOUCH_MAX_MS=20000
[ $COMATOZE_SF_RT_PRIO -lt 1 ] && COMATOZE_SF_RT_PRIO=2
[ $COMATOZE_SF_RT_PRIO -gt 99 ] && COMATOZE_SF_RT_PRIO=99
[ $COMATOZE_VSYNC_POLL -lt 10 ] && COMATOZE_VSYNC_POLL=60
TOUCH_MAX_CS=$((TOUCH_MAX_MS / 10))

secs() { printf '%d.%03d' "$(( $1 / 1000 ))" "$(( $1 % 1000 ))"; }
if sleep 0.05 2>/dev/null; then
  SLEEP_ON=$(secs "$POLL_ON_MS"); SLEEP_OFF=$(secs "$POLL_OFF_MS"); SLEEP_LOCK=0.01
else
  SLEEP_ON=1; SLEEP_OFF=1; SLEEP_LOCK=""
fi

cs() { _i=${1%.*}; _f=${1#*.}; _f=${_f#0}; CS=$((_i * 100 + ${_f:-0})); }

kthreads() {
  for d in $PROC/[0-9]*; do
    [ -s $d/cmdline ] && continue
    read -r c < $d/comm 2>/dev/null || continue
    echo "${d##*/} $c"
  done | grep -E "^[0-9]+ ($1)" | cut -d' ' -f1
}

CHRT_HELP=$(chrt --help 2>&1)
case "$CHRT_HELP" in
  *"PID [PRIORITY]"*) CHRT_STYLE=toybox;;
  *"[PRIO] [PID"*|*"PRIO PID"*|*"prio pid"*) CHRT_STYLE=util;;
  *) CHRT_STYLE=auto;;
esac
fifo() {
  [ -n "$1" ] && [ -n "$2" ] || return 1
  case "$CHRT_STYLE" in
    toybox) chrt -f -p "$1" "$2" 2>/dev/null;;
    util)   chrt -f -p "$2" "$1" 2>/dev/null;;
    *)      chrt -f -p "$1" "$2" 2>/dev/null || chrt -f -p "$2" "$1" 2>/dev/null;;
  esac
}

apply_input_prio() {
  ss=$(pidof system_server | cut -d' ' -f1)
  [ -n "$ss" ] || return
  for t in $PROC/$ss/task/*; do
    read -r c < $t/comm 2>/dev/null || continue
    case "$c" in
      InputReader|InputDispatcher) fifo ${t##*/} $INPUT_PRIO && log "$c tid ${t##*/} FIFO $INPUT_PRIO";;
    esac
  done
  echo "$ss" > $ST/ss
}

stat_inc() {
  c=0; [ -f $ST/stat_$1 ] && read -r c < $ST/stat_$1
  echo $(( ${c:-0} + 1 )) > $ST/stat_$1
}

gpu_find() {
  for d in $SYS/class/devfreq/*; do
    case "${d##*/}" in *mali*|*gpu*) echo "$d"; return;; esac
  done
}

lock() {
  i=0
  while ! mkdir "$ST/lock" 2>/dev/null; do
    i=$((i + 1))
    if [ $i -ge 300 ]; then rm -rf "$ST/lock"; i=0; fi
    [ -n "$SLEEP_LOCK" ] && sleep "$SLEEP_LOCK"
  done
}
unlock() { rmdir "$ST/lock" 2>/dev/null; }

gpu_up() {
  pct=$1; [ -n "$pct" ] || pct=$GPU_BOOST_PCT
  g=${GPU_NODE:-$(gpu_find)}
  [ -n "$g" ] && [ -w "$g/min_freq" ] || return 0
  [ -f $ST/gpu_orig ] || { read -r o < $g/min_freq 2>/dev/null && echo "$g $o" > $ST/gpu_orig; }
  read -r mx < $g/max_freq 2>/dev/null || return 0
  read -r cur < $g/min_freq 2>/dev/null
  bf=$((mx * pct / 100))
  [ "${bf:-0}" -gt "${cur:-0}" ] && echo $bf > $g/min_freq 2>/dev/null
  return 0
}
gpu_down() {
  [ -f $ST/gpu_orig ] || return
  read -r g o < $ST/gpu_orig
  echo "$o" > $g/min_freq 2>/dev/null
  rm -f $ST/gpu_orig
}

gov_turbo_up() {
  [ "$GOV_TURBO" = "1" ] || return 0
  for p in $SYS/devices/system/cpu/cpufreq/policy*; do
    [ -d "$p" ] || continue
    n=${p##*policy}
    if [ -f $p/schedutil/up_rate_limit_us ] && [ ! -f $ST/up_rate.$n ]; then
      read -r a < $p/schedutil/up_rate_limit_us 2>/dev/null && echo "$p $a" > $ST/up_rate.$n
      read -r b < $p/schedutil/down_rate_limit_us 2>/dev/null && echo "$p $b" > $ST/down_rate.$n
      echo "$UP_RATE_US" > $p/schedutil/up_rate_limit_us 2>/dev/null
      echo "$DOWN_RATE_US" > $p/schedutil/down_rate_limit_us 2>/dev/null
    fi
  done
}
gov_turbo_down() {
  for f in $ST/up_rate.* $ST/down_rate.*; do
    [ -f "$f" ] || continue
    read -r p a < "$f"
    case "$f" in
      */up_rate.*) [ -w $p/schedutil/up_rate_limit_us ] && echo "$a" > $p/schedutil/up_rate_limit_us 2>/dev/null;;
      */down_rate.*) [ -w $p/schedutil/down_rate_limit_us ] && echo "$a" > $p/schedutil/down_rate_limit_us 2>/dev/null;;
    esac
    rm -f "$f"
  done
}

uclamp_up() {
  [ "$UCLAMP_BOOST" = "1" ] || return 0
  i=0
  for c in $SYS/fs/cgroup/top-app $DEV/cpuctl/top-app; do
    [ -f $c/cpu.uclamp.min ] || continue
    i=$((i + 1))
    [ -f $ST/uclamp.$i ] || { read -r o < $c/cpu.uclamp.min 2>/dev/null && echo "$c $o" > $ST/uclamp.$i; }
    v=$UCLAMP_BOOST_VAL
    case "$(cat $c/cpu.uclamp.min 2>/dev/null)" in
      *.*)
        v=$(awk "BEGIN{printf \"%.2f\", $UCLAMP_BOOST_VAL * 100 / 1024}" 2>/dev/null);;
    esac
    [ -n "$v" ] || v=$UCLAMP_BOOST_VAL
    echo "$v" > $c/cpu.uclamp.min 2>/dev/null
  done
}
uclamp_down() {
  for f in $ST/uclamp.*; do
    [ -f "$f" ] || continue
    read -r c o < "$f"
    [ -w "$c/cpu.uclamp.min" ] && echo "$o" > "$c/cpu.uclamp.min" 2>/dev/null
    rm -f "$f"
  done
}

tb_up() {
  lvl=$1
  case "$lvl" in
    e) pct=$EDGE_BOOST_PCT;;
    s) pct=$SWIPE_BOOST_PCT;;
    *) pct=$BOOST_PCT;;
  esac
  lock
  while read -r n p; do
    [ -f $ST/orig.$n ] || { read -r o < $p/scaling_min_freq 2>/dev/null && echo "$o" > $ST/orig.$n; }
    read -r mx < $p/scaling_max_freq 2>/dev/null || continue
    read -r cur < $p/scaling_min_freq 2>/dev/null
    bf=$((mx * pct / 100))
    [ "${bf:-0}" -gt "${cur:-0}" ] && echo $bf > $p/scaling_min_freq 2>/dev/null
  done < $ST/pol
  case "$lvl" in
    e) [ "$GPU_BOOST" = "1" ] && gpu_up $GPU_BOOST_PCT;;
    s) if [ "$GPU_BOOST" = "1" ]; then gpu_up $GPU_BOOST_PCT; elif [ "$GPU_TOUCH_BOOST" = "1" ]; then gpu_up $GPU_TOUCH_PCT; fi;;
    *) [ "$GPU_TOUCH_BOOST" = "1" ] && gpu_up $GPU_TOUCH_PCT;;
  esac
  gov_turbo_up
  uclamp_up
  unlock
}

tb_down() {
  force=$1
  lock
  if [ -e "$ST/touch" ] && [ "$force" != "force" ]; then unlock; return 0; fi
  while read -r n p; do
    [ -f $ST/orig.$n ] || continue
    read -r o < $ST/orig.$n
    echo "$o" > $p/scaling_min_freq 2>/dev/null
    rm -f $ST/orig.$n
  done < $ST/pol
  gpu_down
  gov_turbo_down
  uclamp_down
  rm -f $ST/on $ST/e $ST/s $ST/l
  unlock
}

start_boost() {
  read -r up _ < $PROC/uptime 2>/dev/null
  [ -n "$up" ] && echo "$up" > $ST/last
  : > $ST/on
  tb_up "${1:-n}"
  stat_inc down
}

tb_reader() {
  dev=$1
  props=$(getevent -pl "$dev" 2>/dev/null)
  ymax=$(printf '%s\n' "$props" | sed -n 's/.*ABS_MT_POSITION_Y.*max \([0-9]*\).*/\1/p' | head -n 1)
  case "$ymax" in ''|*[!0-9]*) ymax=0;; esac
  xmax=$(printf '%s\n' "$props" | sed -n 's/.*ABS_MT_POSITION_X.*max \([0-9]*\).*/\1/p' | head -n 1)
  case "$xmax" in ''|*[!0-9]*) xmax=0;; esac
  BTN_SUPPORT=0
  printf '%s\n' "$props" | grep -q BTN_TOUCH && BTN_SUPPORT=1
  topy=$((ymax * EDGE_TOP_PCT / 100)); boty=$((ymax * (100 - EDGE_BOTTOM_PCT) / 100))
  sidel=$((xmax * SIDE_EDGE_PCT / 100)); sider=$((xmax - sidel))
  x=-1; y=-1; px=-1; py=-1
  log "reader $dev: x<=$sidel / x>=$sider (xmax=$xmax) | y<=$topy / y>=$boty (ymax=$ymax) btn=$BTN_SUPPORT"
  getevent "$dev" 2>/dev/null | while read -r line; do
    case "$line" in
      "0001 014a "*)
        v=${line##* }
        if [ "$v" = "00000001" ]; then
          px=-1; py=-1
          : > $ST/touch
          [ -e $ST/on ] || start_boost n
        else
          rm -f $ST/touch
        fi
        ;;
      "0003 0039 "*)
        v=${line##* }
        if [ "$v" != "ffffffff" ]; then
          px=-1; py=-1
          : > $ST/touch
          [ -e $ST/on ] || start_boost n
        elif [ "$BTN_SUPPORT" = "0" ]; then
          rm -f $ST/touch
        fi
        ;;
      "0003 0035 "*) x=$((0x${line##* })) ;;
      "0003 0036 "*) y=$((0x${line##* })) ;;
      "0000 0000 00000000")
        read -r up _ < $PROC/uptime 2>/dev/null
        [ -n "$up" ] && echo "$up" > $ST/last
        edge=0; why=n; sw=0
        if [ "$EDGE_BOOST" = "1" ]; then
          if [ $ymax -gt 0 ] && [ $y -ge 0 ]; then
            [ $y -le $topy ] && { edge=1; why=top; }
            [ $y -ge $boty ] && { edge=1; [ $why = n ] && why=bot; }
          fi
          if [ $xmax -gt 0 ] && [ $x -ge 0 ] && [ $SIDE_EDGE_PCT -gt 0 ]; then
            if [ $x -le $sidel ] || [ $x -ge $sider ]; then edge=1; [ $why = n ] && why=side; fi
          fi
        fi
        if [ "$SWIPE_BOOST" = "1" ] && [ $x -ge 0 ] && [ $y -ge 0 ]; then
          if [ $px -ge 0 ] && [ $py -ge 0 ]; then
            dx=$((x - px)); [ $dx -lt 0 ] && dx=$((0 - dx))
            dy=$((y - py)); [ $dy -lt 0 ] && dy=$((0 - dy))
            [ $((dx + dy)) -ge $SWIPE_PX ] && sw=1
          fi
        fi
        [ $x -ge 0 ] && px=$x
        [ $y -ge 0 ] && py=$y
        lvl=n
        [ $sw = 1 ] && lvl=s
        [ $edge = 1 ] && lvl=e
        if [ ! -e $ST/on ]; then
          : > $ST/on
          [ $edge = 1 ] && : > $ST/e
          [ $sw = 1 ] && : > $ST/s
          tb_up $lvl
          stat_inc $why
        else
          if [ $edge = 1 ] && [ ! -e $ST/e ]; then
            : > $ST/e
            tb_up e
            stat_inc $why
          fi
          if [ $sw = 1 ] && [ ! -e $ST/s ]; then
            : > $ST/s
            tb_up s
            stat_inc swipe
          fi
        fi
        ;;
    esac
  done
}

tb_launch() {
  first=1
  logcat -b events -T 1 -v brief wm_create_activity:I wm_restart_activity:I wm_pause_activity:I wm_task_to_front:I am_create_activity:I am_restart_activity:I am_pause_activity:I am_task_to_front:I '*:S' 2>/dev/null | while read -r line; do
    case "$line" in ''|*"beginning of"*) continue;; esac
    if [ $first = 1 ]; then first=0; continue; fi
    read -r up _ < $PROC/uptime 2>/dev/null
    [ -n "$up" ] && echo "$up" > $ST/last
    : > $ST/on; : > $ST/e; : > $ST/l
    stat_inc launch
    tb_up e
  done
}

tb_release() {
  k=0
  while [ -e $ST/run ]; do
    if [ -e $ST/on ]; then sleep "$SLEEP_ON"; else sleep "$SLEEP_OFF"; fi
    k=$((k + 1))
    if [ -e $ST/on ]; then
      read -r up _ < $PROC/uptime 2>/dev/null
      read -r last < $ST/last 2>/dev/null
      cs "$up"; now=$CS; cs "$last"; elapsed=$((now - CS))
      if [ -e $ST/touch ]; then
        [ $elapsed -ge $TOUCH_MAX_CS ] && { rm -f $ST/touch; tb_down; }
      else
        H=$BOOST_HOLD_MS
        [ -e $ST/s ] && [ $SWIPE_HOLD_MS -gt $H ] && H=$SWIPE_HOLD_MS
        [ -e $ST/e ] && [ $EDGE_HOLD_MS -gt $H ] && H=$EDGE_HOLD_MS
        [ -e $ST/l ] && [ $LAUNCH_HOLD_MS -gt $H ] && H=$LAUNCH_HOLD_MS
        [ $elapsed -ge $((H / 10)) ] && tb_down
      fi
    fi
    if [ $k -ge 80 ]; then
      k=0
      if [ $INPUT_PRIO -gt 0 ]; then
        cur=$(pidof system_server | cut -d' ' -f1)
        [ -n "$cur" ] && [ "$cur" != "$(cat $ST/ss 2>/dev/null)" ] && apply_input_prio
      fi
    fi
  done
  tb_down force
}

wv() {
  [ -e "$1" ] || return 1
  if printf '%s\n' "$2" > "$1" 2>/dev/null; then
    [ "$CLOG" = "1" ] && log "comatoze: $1 <- $2"
    return 0
  fi
  cur=$(head -n 1 "$1" 2>/dev/null)
  case "$cur" in
    *"$2"*) [ "$CLOG" = "1" ] && log "comatoze: $1 sudah $2"; return 0;;
  esac
  [ "$CLOG" = "1" ] && log "comatoze: gagal $1 <- $2"
  return 1
}

prop_set() {
  [ -n "$1" ] || return 0
  mkdir -p "$ST/porig" 2>/dev/null
  [ -f "$ST/porig/$1" ] || getprop "$1" > "$ST/porig/$1" 2>/dev/null
  if [ -n "$RP" ]; then
    "$RP" -n "$1" "$2" 2>/dev/null || "$RP" "$1" "$2" 2>/dev/null
  else
    setprop "$1" "$2" 2>/dev/null
  fi
  [ "$CLOG" = "1" ] && log "comatoze: prop $1=$2"
}

prop_del() {
  [ -n "$1" ] || return 0
  [ -n "$(getprop "$1" 2>/dev/null)" ] || return 0
  mkdir -p "$ST/porig" 2>/dev/null
  [ -f "$ST/porig/$1" ] || getprop "$1" > "$ST/porig/$1" 2>/dev/null
  [ -n "$RP" ] && { "$RP" -d "$1" 2>/dev/null || "$RP" -n -d "$1" 2>/dev/null; }
  [ "$CLOG" = "1" ] && log "comatoze: prop hapus $1"
}

comatoze_static_props() {
  prop_set debug.sf.set_binder_thread_rt 1
  [ "$COMATOZE_ADPF" = "1" ] && {
    prop_set debug.sf.enable_adpf_cpu_hint true
    prop_set debug.hwui.use_hint_manager true
    prop_set debug.hwui.use_adpf_cpu_hint true
  }
  [ "$COMATOZE_SKIA" = "1" ] && {
    prop_set debug.hwui.skia_atrace_enabled false
    prop_set debug.hwui.skia_tracing_enabled false
    prop_set debug.hwui.use_buffer_age true
    prop_set debug.hwui.use_partial_updates true
  }
  [ "$COMATOZE_HWC" = "1" ] && {
    prop_set debug.sf.hwc.min.duration 0
    prop_set vendor.debug.sf.hwc.min.duration 0
    prop_set debug.sf.layer_caching_active_layer_timeout_ms 3000
  }
  prop_set debug.sf.set_touch_timer_ms "$COMATOZE_TOUCH_TIMER_MS"
  prop_set debug.sf.set_idle_timer_ms "$COMATOZE_IDLE_TIMER_MS"
}

comatoze_get_vsync() {
  if [ "$COMATOZE_FPS" -gt 0 ]; then echo $((1000000000 / COMATOZE_FPS)); return; fi
  v=$(dumpsys SurfaceFlinger --latency 2>/dev/null | head -n 1 | tr -dc '0-9')
  case "$v" in ''|*[!0-9]*) v=0;; esac
  if [ "$v" -ge 1000000 ] && [ "$v" -le 1000000000 ]; then echo "$v"; return; fi
  v=$(dumpsys SurfaceFlinger 2>/dev/null | grep -m1 -iE 'VSYNC period|vsyncPeriod' | grep -oE '[0-9]{6,}' | head -n 1)
  case "$v" in ''|*[!0-9]*) v=0;; esac
  if [ "$v" -ge 1000000 ] && [ "$v" -le 1000000000 ]; then echo "$v"; return; fi
  v=$(dumpsys display 2>/dev/null | grep -m1 -oE 'fps=[0-9.]+' | head -n 1 | cut -d= -f2 | cut -d. -f1)
  case "$v" in ''|*[!0-9]*) v=60;; esac
  [ "$v" -lt 24 ] && v=60
  [ "$v" -gt 240 ] && v=60
  echo $((1000000000 / v))
}

comatoze_vsync() {
  oldlog=$CLOG; [ "$1" = "quiet" ] && CLOG=0
  vs=$(comatoze_get_vsync)
  fps=$(( (1000000000 + vs / 2) / vs ))
  ve=$((vs * 80 / 100))
  vf=$((vs * 60 / 100))
  rem=$(( (ve + vf) % vs ))
  off_app=$((vs - rem))
  off_sf=$((vs - vf))
  [ "$vs" -le 10000000 ] && mult=0.85 || mult=0.75
  fmt=$(awk "BEGIN{printf \"%.6f\", ($vs/1000000000)*$mult}" 2>/dev/null)
  [ -n "$fmt" ] || fmt=0
  b=$(cat $PROC/sys/kernel/perf_cpu_time_max_percent 2>/dev/null)
  case "$b" in ''|*[!0-9]*|0) b=25;; esac
  cpu=$(cat $ST/cpu_pct 2>/dev/null)
  case "$cpu" in ''|*[!0-9]*) cpu=;; esac
  if [ -z "$cpu" ]; then
    load=$(cut -d' ' -f1 $PROC/loadavg 2>/dev/null)
    [ -n "$load" ] || load=0
    cpu=$(awk "BEGIN{l=$load/$b; printf \"%d\", 35 + (l*15)/(1+l)}" 2>/dev/null)
    [ -n "$cpu" ] || cpu=35
    echo "$cpu" > $ST/cpu_pct
  fi

  for p in debug.sf.use_phase_offsets_as_durations \
           debug.sf.phase_offset_threshold_for_next_vsync_ns \
           debug.sf.earlyGl_phase_offset_ns debug.sf.earlyGl_app_phase_offset_ns \
           debug.sf.late_phase_offset_ns debug.sf.late_app_phase_offset_ns \
           debug.sf.high_fps_earlyGl_phase_offset_ns \
           debug.sf.high_fps_earlyGl_app_phase_offset_ns \
           debug.sf.early.sf.duration debug.sf.early.app.duration \
           debug.sf.earlyGl.sf.duration debug.sf.earlyGl.app.duration \
           debug.sf.late.sf.duration debug.sf.late.app.duration \
           debug.sf.high_fps.early.sf.duration debug.sf.high_fps.early.app.duration \
           debug.sf.high_fps.earlyGl.sf.duration debug.sf.high_fps.earlyGl.app.duration \
           debug.sf.high_fps.late.sf.duration debug.sf.high_fps.late.app.duration; do
    prop_del "$p"
  done

  f=$ST/vsync.prop.new
  : > "$f"
  echo "ro.surface_flinger.vsync_sf_event_phase_offset_ns=$off_sf" >> "$f"
  echo "ro.surface_flinger.vsync_event_phase_offset_ns=$off_app" >> "$f"
  for p in debug.sf.early_phase_offset_ns debug.sf.early_gl_phase_offset_ns \
           debug.sf.high_fps_early_phase_offset_ns debug.sf.high_fps_early_gl_phase_offset_ns \
           debug.sf.high_fps_late_sf_phase_offset_ns; do
    echo "$p=$off_sf" >> "$f"
  done
  for p in debug.sf.early_app_phase_offset_ns debug.sf.early_gl_app_phase_offset_ns \
           debug.sf.high_fps_early_app_phase_offset_ns \
           debug.sf.high_fps_early_gl_app_phase_offset_ns \
           debug.sf.high_fps_late_app_phase_offset_ns; do
    echo "$p=$off_app" >> "$f"
  done
  echo "debug.sf.hwc.min.duration=0" >> "$f"
  echo "debug.sf.layer_caching_active_layer_timeout_ms=3000" >> "$f"
  echo "debug.hwui.target_cpu_time_percent=$cpu" >> "$f"
  echo "debug.sf.frame_rate_multiple_threshold=$fmt" >> "$f"

  if [ -f "$ST/vsync.prop" ] && cmp -s "$f" "$ST/vsync.prop"; then
    rm -f "$f"
    [ "$CLOG" = "1" ] && log "comatoze: vsync tetap ${fps}Hz (${vs}ns)"
  else
    while IFS='=' read -r k v; do
      case "$k" in
        ro.surface_flinger.vsync_event_phase_offset_ns|ro.surface_flinger.vsync_sf_event_phase_offset_ns|\
        debug.sf.early_phase_offset_ns|debug.sf.early_app_phase_offset_ns|\
        debug.sf.early_gl_phase_offset_ns|debug.sf.early_gl_app_phase_offset_ns|\
        debug.sf.high_fps_early_phase_offset_ns|debug.sf.high_fps_early_app_phase_offset_ns|\
        debug.sf.high_fps_early_gl_phase_offset_ns|debug.sf.high_fps_early_gl_app_phase_offset_ns|\
        debug.sf.high_fps_late_sf_phase_offset_ns|debug.sf.high_fps_late_app_phase_offset_ns|\
        debug.sf.hwc.min.duration|debug.sf.layer_caching_active_layer_timeout_ms|\
        debug.sf.frame_rate_multiple_threshold|debug.hwui.target_cpu_time_percent)
          prop_set "$k" "$v";;
      esac
    done < "$f"
    cp -f "$f" "$ST/vsync.prop" 2>/dev/null
    rm -f "$f"
    echo "$fps" > "$ST/vsync.fps"
    [ "$CLOG" = "1" ] && log "comatoze: vsync ${fps}Hz app=${ve}ns sf=${vf}ns offset app=${off_app} sf=${off_sf} (cache boot berikutnya)"
  fi
  CLOG=$oldlog
}

comatoze_mali() {
  m=""
  for d in /sys/class/misc/mali0/device /sys/devices/platform/soc/*mali* /sys/devices/platform/*mali*; do
    [ -d "$d" ] && { m=$d; break; }
  done
  [ -n "$m" ] || return 0
  wv $m/scheduling/serialize_jobs none
  wv $m/js_ctx_scheduling_mode 1
  wv $m/power_policy coarse_demand
  wv $m/dvfs_period 50
  wv $m/js_scheduling_period 50
  wv /proc/mali/dvfs_enable 1
}

comatoze_cpuset() {
  oldlog=$CLOG; [ "$1" = "quiet" ] && CLOG=0
  if [ -w /dev/cpuset/tasks ]; then
    n=0
    for pid in $(ps -A -o pid,args 2>/dev/null | grep -E 'surfaceflinger|graphics\.composer|hwcomposer|gpuservice' | grep -v grep | awk '{print $1}'); do
      [ -d /proc/$pid ] || continue
      for t in /proc/$pid/task/*; do
        [ -e "$t" ] || continue
        echo "${t##*/}" > /dev/cpuset/tasks 2>/dev/null && n=$((n + 1))
      done
    done
    [ "$CLOG" = "1" ] && [ $n -gt 0 ] && log "comatoze: $n thread SF/composer/gpuservice -> cpuset root"
  fi
  CLOG=$oldlog
}

comatoze_ged() {
  d=/sys/module/ged/parameters
  if [ -d "$d" ]; then
    fps=$COMATOZE_FPS
    if [ "$fps" -le 0 ]; then
      fps=$(cat $ST/vsync.fps 2>/dev/null)
      case "$fps" in ''|*[!0-9]*) fps=0;; esac
    fi
    [ "$fps" -gt 0 ] && wv $d/gx_dfps "$fps"
    wv $d/gx_game_mode 1
    wv $d/gx_3D_benchmark_on 0
    wv $d/is_GED_KPI_enabled 0
    wv $d/enable_gpu_boost 0
    wv $d/ged_boost_enable 0
    wv $d/ged_smart_boost 0
    wv $d/gx_fb_dvfs_margin 25
    wv $d/gpu_dvfs_enable 1
    wv $d/ged_monitor_3D_fence_disable 0
    wv $d/ged_monitor_3D_fence_debug 0
    wv $d/ged_log_perf_trace_enable 0
    wv $d/ged_log_trace_enable 0
    wv $d/gpu_bw_err_debug 0
    wv $d/gx_frc_mode 0
    wv $d/gpu_debug_enable 0
  fi
  wv /sys/devices/platform/gpu/dvfs_enable 1
  wv /sys/kernel/debug/tracing/events/mtk_events/enable 0
  if [ -e /sys/kernel/ged/hal/dcs_mode ]; then
    wv /sys/kernel/ged/hal/dcs_mode "$COMATOZE_DCS_CODE"
    case "$(tr '\n' ' ' < /sys/kernel/ged/hal/dcs_mode 2>/dev/null)" in
      *"is disabled"*) [ "$COMATOZE_DCS_CODE" -gt 0 ] && log "comatoze: dcs_mode tidak didukung kernel ini (no-op, aman)";;
    esac
  fi
}

comatoze_fpsgo() {
  p=/sys/module/mtk_fpsgo/parameters
  if [ -d "$p" ]; then
    wv $p/bhr 1
    wv $p/bhr_opp 1
    wv $p/fstb_separate_runtime_enable 1
  fi
  wv /sys/kernel/fpsgo/common/fpsgo_enable 1
  wv /sys/kernel/fpsgo/common/stop_boost 0
  wv /sys/kernel/fpsgo/fstb/margin_mode 1
  wv /sys/kernel/fpsgo/fstb/margin_mode_gpu 1
  wv /sys/kernel/fpsgo/fbt/ultra_rescue 1
  wv /sys/kernel/debug/fpsgo/common/fpsgo_enable 1
  wv /sys/kernel/debug/fpsgo/common/rescue_enable_by_pid 1
  wv /sys/kernel/debug/fpsgo/common/force_onoff 1
}

comatoze_uclamp() {
  wv /dev/cpuctl/system/cpu.uclamp.min 20.00
  wv /dev/cpuctl/system/uclamp.min 20.00
  wv /proc/sys/kernel/sched_util_clamp_min 0
}

comatoze_gpu_aging() {
  wv /proc/gpufreqv2/aging_mode disable
  wv /proc/gpufreq/gpufreq_aging_enable 0
}

comatoze_pvr() {
  p=/sys/module/pvrsrvkm/parameters
  if [ -d "$p" ]; then
    wv $p/gpu_power 2
    wv $p/EmuMaxFreq 2
    wv $p/HTBufferSizeInKB 512
    wv $p/EnableFWContextSwitch 1
    wv $p/DisableClockGating 1
    wv $p/gPVRDebugLevel 0
    wv $p/gpu_dvfs_enable 1
  fi
  a=/sys/kernel/debug/pvr/apphint
  if [ -d "$a" ]; then
    wv $a/CacheOpConfig 1
    wv $a/CacheOpUMKMThresholdSize 512
    wv $a/EnableFTraceGPU 0
    wv $a/HTBOperationMode 2
    wv $a/TimeCorrClock 1
    wv $a/0/DisableFEDLogging 1
  fi
}

comatoze_rotator() {
  wv /sys/kernel/debug/sde_rotator0/clk_always_on 1
  d=/sys/class/devfreq/sde_rotator0
  if [ -d "$d" ]; then
    wv $d/governor performance
    mx=$(cat $d/max_freq 2>/dev/null)
    case "$mx" in ''|*[!0-9]*) ;; *) wv $d/min_freq "$mx";; esac
  fi
}

comatoze_touchboost() {
  for p in /sys/power/pnpmgr/touch_boost /proc/pnpmgr/touch_boost \
           /sys/kernel/pnpmgr/touch_boost /sys/module/pnpmgr/parameters/touch_boost \
           /sys/module/pnpmgr/parameters/touchboost; do
    wv "$p" 1
  done
  wv /sys/module/msm_performance/parameters/touchboost 1
  wv /sys/module/msm_performance/parameters/touch_boost 1
}

comatoze_sf_rt() {
  oldlog=$CLOG; [ "$1" = "quiet" ] && CLOG=0
  n=0
  for sf in $(pidof surfaceflinger 2>/dev/null); do
    fifo $sf $COMATOZE_SF_RT_PRIO && n=$((n + 1))
    [ "$COMATOZE_SF_BINDER_RT" = "1" ] || continue
    for t in /proc/$sf/task/*; do
      c=$(cat $t/comm 2>/dev/null)
      case "$c" in
        binder:*|HwBinder:*) fifo ${t##*/} $COMATOZE_SF_RT_PRIO && n=$((n + 1));;
      esac
    done
  done
  [ "$CLOG" = "1" ] && [ $n -gt 0 ] && log "comatoze: SF main+binder FIFO $COMATOZE_SF_RT_PRIO ($n thread)"
  CLOG=$oldlog
}

comatoze_engine() {
  [ "$COMATOZE_ENGINE" = "1" ] || { log "comatoze: engine off"; return 0; }
  log "comatoze: mulai engine Comatoze 3.0 style"
  [ "$COMATOZE_PROPS" = "1" ] && comatoze_static_props
  [ "$COMATOZE_MALI" = "1" ] && comatoze_mali
  [ "$COMATOZE_CPUSET" = "1" ] && comatoze_cpuset
  [ "$COMATOZE_GED" = "1" ] && comatoze_ged
  [ "$COMATOZE_FPSGO" = "1" ] && comatoze_fpsgo
  [ "$COMATOZE_UCLAMP" = "1" ] && comatoze_uclamp
  [ "$COMATOZE_GPU_AGING" = "1" ] && comatoze_gpu_aging
  [ "$COMATOZE_PVR" = "1" ] && comatoze_pvr
  [ "$COMATOZE_ROTATOR" = "1" ] && comatoze_rotator
  [ "$COMATOZE_TOUCHBOOST" = "1" ] && comatoze_touchboost
  [ "$COMATOZE_SF_RT" = "1" ] && comatoze_sf_rt
  [ "$COMATOZE_VSYNC" = "1" ] && comatoze_vsync
  log "comatoze: engine selesai"
}

comatoze_daemon() {
  i=0
  iv=$((COMATOZE_VSYNC_POLL / 10)); [ $iv -lt 1 ] && iv=1
  while [ -e $ST/crun ]; do
    [ "$COMATOZE_SF_RT" = "1" ] && comatoze_sf_rt quiet
    i=$((i + 1))
    if [ $i -ge $iv ]; then
      i=0
      [ "$COMATOZE_CPUSET" = "1" ] && comatoze_cpuset quiet
      [ "$COMATOZE_VSYNC" = "1" ] && comatoze_vsync quiet
    fi
    sleep 10
  done
}

case "$1" in
  reader) tb_reader "$2"; exit 0;;
  release) tb_release; exit 0;;
  launch) tb_launch; exit 0;;
  comatoze) comatoze_engine; exit 0;;
  comatoze-daemon) comatoze_daemon; exit 0;;
  stats)
    for k in n top bot side swipe launch down; do
      c=0; [ -f $ST/stat_$k ] && read -r c < $ST/stat_$k
      printf '%s=%s ' "$k" "${c:-0}"
    done
    echo
    echo "(n=sentuhan biasa, top=tepi atas/QS, bot=tepi bawah, side=tepi samping/back,"
    echo " swipe=gestur/scroll, launch=buka-tutup app, down=sentuhan instan)"
    echo "reset: sh $0 resetstats"
    exit 0;;
  resetstats) rm -f $ST/stat_*; echo "penghitung direset"; exit 0;;
esac

if [ -f $ST/pid ]; then
  bid=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)
  if [ -n "$bid" ] && [ "$bid" != "$(cat $ST/bootid 2>/dev/null)" ]; then
    echo "$bid" > $ST/bootid
    : > $ST/pid
  fi
  alive=0
  while read -r p; do
    [ -n "$p" ] && kill -0 "$p" 2>/dev/null && alive=1
  done < $ST/pid
  [ $alive = 1 ] && exit 0
fi
for p in $(ps -A -o pid,args 2>/dev/null | grep 'touchboost_universal_mtk/service.sh' | grep -v grep | awk '{print $1}'); do
  case "$p" in ''|*[!0-9]*) continue;; esac
  [ "$p" = "$$" ] && continue
  kill -9 "$p" 2>/dev/null
done
: > $ST/pid

until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
sleep $BOOT_WAIT
log "=== TouchBoost v5.1 | $(getprop ro.product.model) / $(getprop ro.hardware) ==="

TOUCH_IRQ_RE='touch|tpd|mtk-tp|[-_]ts|goodix|nt36|nvt|synaptic|focal|fts|ilitek|himax|chipone|gt1x|gsl|omnivis|ovt|tcm'
TOUCH_TH_RE='ovt_tcm|fts_|goodix|nt36|nvt|synaptic|focal|ilitek|himax|chipone|gt1x|gsl|sec_touch|touch|tpd|mtk_tp|input_tp|tp_|ts_|spi[0-9]'

bigmax=0
for p in $SYS/devices/system/cpu/cpufreq/policy*; do
  [ -d $p ] || continue
  read -r m < $p/cpuinfo_max_freq 2>/dev/null
  [ "${m:-0}" -gt $bigmax ] && bigmax=$m
done
bigcpus=""; littlecpus=""
for p in $SYS/devices/system/cpu/cpufreq/policy*; do
  [ -d $p ] || continue
  read -r m < $p/cpuinfo_max_freq 2>/dev/null
  cp=$(cat $p/related_cpus 2>/dev/null)
  if [ "${m:-0}" -eq $bigmax ]; then bigcpus="$bigcpus $cp"; else littlecpus="$littlecpus $cp"; fi
done
mask=0; for c in $bigcpus; do mask=$((mask | (1 << c))); done
BIG_MASK=$(printf '%x' $mask)
log "big=[$bigcpus ] little=[$littlecpus ] mask=0x$BIG_MASK"

if [ "$IRQ_BIG" = "1" ] || [ $IRQ_PRIO -gt 0 ]; then
  grep -iE "$TOUCH_IRQ_RE" $PROC/interrupts 2>/dev/null | while read -r irq rest; do
    irq=${irq%:}
    case "$irq" in ''|*[!0-9]*) continue;; esac
    if [ "$IRQ_BIG" = "1" ] && [ -w $PROC/irq/$irq/smp_affinity ]; then
      echo $BIG_MASK > $PROC/irq/$irq/smp_affinity 2>/dev/null && log "irq $irq -> 0x$BIG_MASK"
    fi
    if [ $IRQ_PRIO -gt 0 ]; then
      for pid in $(kthreads "irq/$irq-"); do
        fifo $pid $IRQ_PRIO && log "irq thread $pid FIFO $IRQ_PRIO"
      done
    fi
  done
fi

if [ $TP_PRIO -gt 0 ]; then
  for pid in $(kthreads "$TOUCH_TH_RE"); do
    fifo $pid $TP_PRIO && log "kthread $pid ($(cat $PROC/$pid/comm 2>/dev/null)) FIFO $TP_PRIO"
  done
fi

[ $INPUT_PRIO -gt 0 ] && apply_input_prio

if [ "$BG_CPUSET" = "1" ] && [ -n "$littlecpus" ] && [ -w $DEV/cpuset/system-background/cpus ]; then
  lo=99; hi=0
  for c in $littlecpus; do [ $c -lt $lo ] && lo=$c; [ $c -gt $hi ] && hi=$c; done
  echo "$lo-$hi" > $DEV/cpuset/system-background/cpus 2>/dev/null && log "system-background -> $lo-$hi"
fi

if [ $UCLAMP_MIN -gt 0 ]; then
  for c in $SYS/fs/cgroup/top-app $DEV/cpuctl/top-app; do
    [ -f $c/cpu.uclamp.min ] && echo $UCLAMP_MIN > $c/cpu.uclamp.min 2>/dev/null && log "uclamp.min top-app=$UCLAMP_MIN"
  done
fi

if [ "$TOUCH_NODES" = "1" ]; then
  for n in $PROC/sys/kernel/x6882_touch_boost $PROC/sys/kernel/touch_boost $SYS/kernel/touch_boost $SYS/kernel/ged/touch_boost $SYS/kernel/touch_boost_level; do
    [ -f $n ] && echo 50 > $n 2>/dev/null && log "touch_boost=50 di $n"
  done
fi

if [ "$WAKEUP" = "1" ]; then
  for d in $SYS/bus/input/devices/*/power/wakeup; do [ -f $d ] && echo enabled > $d 2>/dev/null; done
fi

if [ "$GOV" = "1" ]; then
  for p in $SYS/devices/system/cpu/cpufreq/policy*; do
    [ -d $p ] || continue
    echo schedutil > $p/scaling_governor 2>/dev/null
    [ -f $p/schedutil/up_rate_limit_us ] && echo 100 > $p/schedutil/up_rate_limit_us 2>/dev/null
    [ -f $p/schedutil/down_rate_limit_us ] && echo 500 > $p/schedutil/down_rate_limit_us 2>/dev/null
  done
  log "governor schedutil + rate limit"
fi

if [ $MINFREQ -gt 0 ]; then
  for p in $SYS/devices/system/cpu/cpufreq/policy*; do
    [ -d $p ] || continue
    read -r mx < $p/cpuinfo_max_freq 2>/dev/null
    [ -n "$mx" ] && echo $((mx * MINFREQ / 100)) > $p/scaling_min_freq 2>/dev/null
  done
  log "min_freq statis ${MINFREQ}%"
fi

if [ "$GPU_LOCK" = "1" ]; then
  for g in $SYS/class/devfreq/*mali* $SYS/class/devfreq/*gpu*; do
    [ -d $g ] || continue
    echo performance > $g/governor 2>/dev/null
    read -r mx < $g/max_freq 2>/dev/null
    [ -n "$mx" ] && echo $mx > $g/min_freq 2>/dev/null
    log "GPU lock $(basename $g)"
  done
fi

: > $ST/pol
for p in $SYS/devices/system/cpu/cpufreq/policy*; do
  [ -d $p ] || continue
  n=${p##*policy}
  read -r m < $p/cpuinfo_max_freq 2>/dev/null
  if [ "$BOOST_ALL" = "1" ] || [ "${m:-0}" -eq $bigmax ]; then echo "$n $p" >> $ST/pol; fi
done

for f in $ST/orig.*; do
  [ -f "$f" ] || continue
  n=${f##*.}; p=$SYS/devices/system/cpu/cpufreq/policy$n
  read -r o < $f; [ -w $p/scaling_min_freq ] && echo "$o" > $p/scaling_min_freq 2>/dev/null
  rm -f $f
done
gpu_down
gov_turbo_down
uclamp_down
rm -rf $ST/lock
rm -f $ST/on $ST/e $ST/s $ST/l $ST/touch

if [ "$COMATOZE_ENGINE" = "1" ]; then
  comatoze_engine
  if [ "$COMATOZE_SF_RT" = "1" ] || [ "$COMATOZE_VSYNC" = "1" ] || [ "$COMATOZE_CPUSET" = "1" ]; then
    : > $ST/crun
    SS=""; command -v setsid >/dev/null 2>&1 && SS=setsid
    $SS sh $0 comatoze-daemon </dev/null >/dev/null 2>&1 &
    echo $! >> $ST/pid
    log "comatoze: daemon aktif (poll ${COMATOZE_VSYNC_POLL}s, SF RT reassert)"
  fi
fi

if [ "$GPU_BOOST" = "1" ] || [ "$GPU_TOUCH_BOOST" = "1" ]; then
  g=${GPU_NODE:-$(gpu_find)}
  if [ -n "$g" ] && [ -w "$g/min_freq" ]; then log "GPU boost: $g (sentuh=${GPU_TOUCH_PCT}% edge=${GPU_BOOST_PCT}%)"; else log "GPU boost: tidak ada devfreq GPU yang bisa ditulis (isi GPU_NODE di config)"; fi
fi

if { [ "$INPUT_BOOST" = "1" ] || [ "$LAUNCH_BOOST" = "1" ]; } && [ -s $ST/pol ]; then
  : > $ST/run
  : > $ST/dev
  SS=""; command -v setsid >/dev/null 2>&1 && SS=setsid
  if [ "$INPUT_BOOST" = "1" ]; then
    for d in $DEV/input/event*; do
      [ -e $d ] || continue
      getevent -pl $d 2>/dev/null | grep -q ABS_MT_POSITION_X || continue
      echo $d >> $ST/dev
      $SS sh $0 reader $d </dev/null >/dev/null 2>&1 &
      echo $! >> $ST/pid
      log "input boost: $d -> normal ${BOOST_PCT}% | swipe ${SWIPE_BOOST_PCT}% | tepi ${EDGE_BOOST_PCT}%"
    done
    [ -s $ST/dev ] || log "input boost: tidak ada layar sentuh terdeteksi"
  fi
  if [ "$LAUNCH_BOOST" = "1" ]; then
    $SS sh $0 launch </dev/null >/dev/null 2>&1 &
    echo $! >> $ST/pid
    log "launch boost: event buka/pindah/tutup activity -> ${EDGE_BOOST_PCT}% CPU + GPU ${LAUNCH_HOLD_MS}ms"
  fi
  $SS sh $0 release </dev/null >/dev/null 2>&1 &
  echo $! >> $ST/pid
fi
log "=== selesai ==="
