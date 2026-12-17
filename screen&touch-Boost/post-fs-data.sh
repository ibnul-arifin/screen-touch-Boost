#!/system/bin/sh
: "${TBD:=/data/adb/touchboost}"
ST=$TBD/state
mkdir -p "$ST/porig" 2>/dev/null

RESAMPLING=0
COMATOZE_ENGINE=1
COMATOZE_PROPS=1
COMATOZE_SKIA=1
COMATOZE_ADPF=1
COMATOZE_HWC=1
COMATOZE_VSYNC=1
COMATOZE_TOUCH_TIMER_MS=180
COMATOZE_IDLE_TIMER_MS=180
[ -f "$TBD/config.sh" ] && . "$TBD/config.sh"

RP=""
for c in resetprop /data/adb/ksu/bin/resetprop /data/adb/magisk/resetprop; do
  if command -v "$c" >/dev/null 2>&1; then RP=$c; break; fi
done

prop_set() {
  [ -n "$1" ] || return 0
  [ -f "$ST/porig/$1" ] || getprop "$1" > "$ST/porig/$1" 2>/dev/null
  if [ -n "$RP" ]; then
    "$RP" -n "$1" "$2" 2>/dev/null || "$RP" "$1" "$2" 2>/dev/null
  else
    setprop "$1" "$2" 2>/dev/null
  fi
}

prop_del() {
  [ -n "$1" ] || return 0
  [ -n "$(getprop "$1" 2>/dev/null)" ] || return 0
  [ -f "$ST/porig/$1" ] || getprop "$1" > "$ST/porig/$1" 2>/dev/null
  [ -n "$RP" ] && { "$RP" -d "$1" 2>/dev/null || "$RP" -n -d "$1" 2>/dev/null; }
}

if [ "$RESAMPLING" = "0" ]; then
  prop_set ro.input.resampling 0
fi

if [ "$COMATOZE_ENGINE" = "1" ] && [ "$COMATOZE_PROPS" = "1" ]; then
  prop_set debug.sf.set_binder_thread_rt 1
  prop_set ro.surface_flinger.use_context_priority true
  prop_set ro.surface_flinger.support_kernel_idle_timer false
  prop_set ro.surface_flinger.set_touch_timer_ms "$COMATOZE_TOUCH_TIMER_MS"
  prop_set ro.surface_flinger.set_idle_timer_ms "$COMATOZE_IDLE_TIMER_MS"
  prop_set debug.sf.set_touch_timer_ms "$COMATOZE_TOUCH_TIMER_MS"
  prop_set debug.sf.set_idle_timer_ms "$COMATOZE_IDLE_TIMER_MS"

  [ "$COMATOZE_HWC" = "1" ] && {
    prop_set debug.sf.hwc.min.duration 0
    prop_set vendor.debug.sf.hwc.min.duration 0
    prop_set debug.sf.layer_caching_active_layer_timeout_ms 3000
  }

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
fi

if [ "$COMATOZE_ENGINE" = "1" ] && [ "$COMATOZE_VSYNC" = "1" ]; then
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
  rm -f "$ST/cpu_pct" 2>/dev/null

  if [ -f "$ST/vsync.prop" ]; then
    while IFS='=' read -r k v; do
      case "$k" in
        ro.surface_flinger.vsync_event_phase_offset_ns|\
        ro.surface_flinger.vsync_sf_event_phase_offset_ns|\
        debug.sf.early_phase_offset_ns|debug.sf.early_app_phase_offset_ns|\
        debug.sf.early_gl_phase_offset_ns|debug.sf.early_gl_app_phase_offset_ns|\
        debug.sf.high_fps_early_phase_offset_ns|debug.sf.high_fps_early_app_phase_offset_ns|\
        debug.sf.high_fps_early_gl_phase_offset_ns|debug.sf.high_fps_early_gl_app_phase_offset_ns|\
        debug.sf.high_fps_late_sf_phase_offset_ns|debug.sf.high_fps_late_app_phase_offset_ns|\
        debug.sf.hwc.min.duration|debug.sf.layer_caching_active_layer_timeout_ms|\
        debug.sf.frame_rate_multiple_threshold|debug.hwui.target_cpu_time_percent)
          prop_set "$k" "$v";;
      esac
    done < "$ST/vsync.prop"
  fi
fi

exit 0
