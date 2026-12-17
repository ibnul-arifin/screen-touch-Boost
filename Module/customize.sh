SKIPUNZIP=0
ui_print "- TouchBoost Universal v5.1 (Comatoze 3.0 engine)"
ui_print "- Config: /data/adb/touchboost/config.sh"
ui_print "- Log   : /data/adb/touchboost/touchboost.log"
ui_print "- Stats : sh /data/adb/modules/touchboost_universal_mtk/service.sh stats"
ui_print "- Engine: sh /data/adb/modules/touchboost_universal_mtk/service.sh comatoze"
set_perm_recursive $MODPATH 0 0 0755 0644
set_perm $MODPATH/service.sh 0 0 0755
set_perm $MODPATH/post-fs-data.sh 0 0 0755
set_perm $MODPATH/uninstall.sh 0 0 0755
mkdir -p /data/adb/touchboost
CFG=/data/adb/touchboost/config.sh
if [ ! -f $CFG ]; then
  cat > $CFG <<'CFG'
RESAMPLING=0
IRQ_BIG=1
IRQ_PRIO=85
TP_PRIO=85
INPUT_PRIO=80
INPUT_BOOST=1
BOOST_PCT=65
BOOST_HOLD_MS=500
BOOST_ALL=1
BG_CPUSET=1
WAKEUP=1
TOUCH_NODES=1
UCLAMP_MIN=0
GOV=0
MINFREQ=0
GPU_LOCK=0

EDGE_BOOST=1
EDGE_TOP_PCT=10
EDGE_BOTTOM_PCT=8
EDGE_BOOST_PCT=95
EDGE_HOLD_MS=1600
SIDE_EDGE_PCT=5

SWIPE_BOOST=1
SWIPE_PX=12
SWIPE_BOOST_PCT=85
SWIPE_HOLD_MS=1100

GPU_BOOST=1
GPU_BOOST_PCT=85
GPU_TOUCH_BOOST=1
GPU_TOUCH_PCT=65
GPU_NODE=

GOV_TURBO=1
UP_RATE_US=0
DOWN_RATE_US=20000
UCLAMP_BOOST=1
UCLAMP_BOOST_VAL=768

LAUNCH_BOOST=1
LAUNCH_HOLD_MS=1800

POLL_ON_MS=100
POLL_OFF_MS=500
TOUCH_MAX_MS=20000

COMATOZE_ENGINE=1
COMATOZE_PROPS=1
COMATOZE_MALI=1
COMATOZE_CPUSET=1
COMATOZE_GED=1
COMATOZE_DCS_CODE=1
COMATOZE_FPSGO=1
COMATOZE_UCLAMP=1
COMATOZE_SKIA=1
COMATOZE_GPU_AGING=1
COMATOZE_VSYNC=1
COMATOZE_HWC=1
COMATOZE_SF_RT=1
COMATOZE_SF_RT_PRIO=2
COMATOZE_SF_BINDER_RT=1
COMATOZE_ADPF=1
COMATOZE_PVR=1
COMATOZE_ROTATOR=1
COMATOZE_TOUCHBOOST=1
COMATOZE_TOUCH_TIMER_MS=180
COMATOZE_IDLE_TIMER_MS=180
COMATOZE_FPS=0
COMATOZE_VSYNC_POLL=60
CFG
else
  add_cfg() { grep -q "^$1=" $CFG || echo "$1=$2" >> $CFG; }
  upgrade_cfg() { grep -q "^$1=$2$" $CFG && sed -i "s/^$1=$2$/$1=$3/" $CFG; }
  add_cfg RESAMPLING 0
  add_cfg IRQ_BIG 1
  add_cfg IRQ_PRIO 85
  add_cfg TP_PRIO 85
  add_cfg INPUT_PRIO 80
  add_cfg INPUT_BOOST 1
  add_cfg BOOST_PCT 65
  add_cfg BOOST_HOLD_MS 500
  add_cfg BOOST_ALL 1
  add_cfg BG_CPUSET 1
  add_cfg WAKEUP 1
  add_cfg TOUCH_NODES 1
  add_cfg UCLAMP_MIN 0
  add_cfg GOV 0
  add_cfg MINFREQ 0
  add_cfg GPU_LOCK 0
  add_cfg EDGE_BOOST 1
  add_cfg EDGE_TOP_PCT 10
  add_cfg EDGE_BOTTOM_PCT 8
  add_cfg EDGE_BOOST_PCT 95
  add_cfg EDGE_HOLD_MS 1600
  add_cfg SIDE_EDGE_PCT 5
  add_cfg SWIPE_BOOST 1
  add_cfg SWIPE_PX 12
  add_cfg SWIPE_BOOST_PCT 85
  add_cfg SWIPE_HOLD_MS 1100
  add_cfg GPU_BOOST 1
  add_cfg GPU_BOOST_PCT 85
  add_cfg GPU_TOUCH_BOOST 1
  add_cfg GPU_TOUCH_PCT 65
  add_cfg GPU_NODE ""
  add_cfg GOV_TURBO 1
  add_cfg UP_RATE_US 0
  add_cfg DOWN_RATE_US 20000
  add_cfg UCLAMP_BOOST 1
  add_cfg UCLAMP_BOOST_VAL 768
  add_cfg LAUNCH_BOOST 1
  add_cfg LAUNCH_HOLD_MS 1800
  add_cfg POLL_ON_MS 100
  add_cfg POLL_OFF_MS 500
  add_cfg TOUCH_MAX_MS 20000
  add_cfg COMATOZE_ENGINE 1
  add_cfg COMATOZE_PROPS 1
  add_cfg COMATOZE_MALI 1
  add_cfg COMATOZE_CPUSET 1
  add_cfg COMATOZE_GED 1
  add_cfg COMATOZE_DCS_CODE 1
  add_cfg COMATOZE_FPSGO 1
  add_cfg COMATOZE_UCLAMP 1
  add_cfg COMATOZE_SKIA 1
  add_cfg COMATOZE_GPU_AGING 1
  add_cfg COMATOZE_VSYNC 1
  add_cfg COMATOZE_HWC 1
  add_cfg COMATOZE_SF_RT 1
  add_cfg COMATOZE_SF_RT_PRIO 2
  add_cfg COMATOZE_SF_BINDER_RT 1
  add_cfg COMATOZE_ADPF 1
  add_cfg COMATOZE_PVR 1
  add_cfg COMATOZE_ROTATOR 1
  add_cfg COMATOZE_TOUCHBOOST 1
  add_cfg COMATOZE_TOUCH_TIMER_MS 180
  add_cfg COMATOZE_IDLE_TIMER_MS 180
  add_cfg COMATOZE_FPS 0
  add_cfg COMATOZE_VSYNC_POLL 60
  upgrade_cfg IRQ_PRIO 80 85
  upgrade_cfg TP_PRIO 80 85
  upgrade_cfg INPUT_PRIO 70 80
  upgrade_cfg BOOST_PCT 50 65
  upgrade_cfg BOOST_HOLD_MS 400 500
  upgrade_cfg EDGE_TOP_PCT 8 10
  upgrade_cfg EDGE_BOTTOM_PCT 7 8
  upgrade_cfg EDGE_BOOST_PCT 75 95
  upgrade_cfg EDGE_HOLD_MS 900 1600
  upgrade_cfg EDGE_HOLD_MS 1200 1600
  upgrade_cfg SIDE_EDGE_PCT 4 5
  upgrade_cfg GPU_BOOST_PCT 70 85
  upgrade_cfg LAUNCH_HOLD_MS 1500 1800
fi
