![Uploading photo_6120670323901403790_w.jpg…]()

## 🚀 Touch Boost & Performance (Core Features)
- **Input Boost** - FIFO priority for `system_server` (`InputReader`/`InputDispatcher`) to improve touch responsiveness
- **CPU Boost** - increases CPU frequency on *big* CPU policies with settings:
  - `BOOST_PCT=65%` - touch boost level
  - `BOOST_HOLD_MS=500ms` - boost duration
  - `BOOST_ALL=1` - boost on all big CPUs
  - `INPUT_BOOST=1` - enable dedicated input boost
  - `LAUNCH_BOOST=1` - boost when opening apps
- **Edge Boost** - boost when touching screen edges:
  - `EDGE_TOP_PCT=10`, `EDGE_BOTTOM_PCT=8`, `SIDE_EDGE_PCT=5`
  - `EDGE_BOOST_PCT=95`, `EDGE_HOLD_MS=1600ms`
- **Swipe Boost** - boost during swipe/gesture actions:
  - `SWIPE_PX=12px`, `SWIPE_BOOST_PCT=85`, `SWIPE_HOLD_MS=1100ms`
- **GPU Boost** - accelerates GPU:
  - `GPU_BOOST_PCT=85%`, `GPU_TOUCH_BOOST=1` (touch GPU), `GPU_TOUCH_PCT=65%`
- **CPU Governor** - set to `schedutil` with `UP_RATE_US=0`, `DOWN_RATE_US=20000us`
- **UClamp Boost** - `UCLAMP_BOOST=1` with value `768` (maximum performance)
- **Boost Nodes** - reads from various kernel paths (`/sys/kernel/touch_boost`, `/sys/power/pnpmgr/touch_boost`, etc.)

## ⚙️ Priority & IRQ Optimization
- **IRQ Priority** - touch IRQ moved to big CPU with priority `85`
- **kthread Priority** - touch threads (`goodix`, `synaptic`, `focal`, etc.) given FIFO priority `85`
- **Input Priority** - `INPUT_PRIO=80` for main input processes
- **Bg CPuset** - background processes locked to little CPUs
- **Touch Nodes** - writes `50` to various kernel touch paths

## ⚡ Power & VSYNC Management
- **VSYNC Optimization** - removes old VSYNC props, applies new phase offsets for smoother animations
- **ADPF CPU Hint** - `debug.sf.enable_adpf_cpu_hint=true`
- **Skia Optimizations** - `debug.hwui.use_buffer_age=true`, `debug.hwui.use_partial_updates=true`
- **HWC (Hardware Compositor) Optimizations** - `debug.sf.hwc.min.duration=0`, `layer_caching_active_layer_timeout_ms=3000`
- **GPU Frequency** - `gpu_up`/`gpu_down` with configurable percentages

## 🛠️ Special Features & Others
- **Resampling** - `ro.input.resampling=0` (disabled default,可从 config 开启)
- **Wakelock** - `WAKEUP=1` - prevents device sleep during boost activities
- **Static Min Freq** - `MINFREQ=0` (0% = use default,可设置百分比)
- **GPU Lock** - `GPU_LOCK=1` - locks GPU to maximum frequency (`performance` governor)
- **Touch Nodes Kernel** - writing to `/sys/kernel/x6882_touch_boost`, `/sys/kernel/touch_boost`, and similar paths
- **Stats & Logging** - tracks statistics (`down`, `top`, `bot`, `swipe`, `launch`) in `/data/adb/touchboost/touchboost.log`
- **Reset Stats** - command `sh $0 resetstats` to clear counters

## 🔄 Automatic & Daemon
- **Service Daemon** - `comatoze_daemon` runs continuously after boot, polling every `COMATOZE_VSYNC_POLL=60` seconds
- **SF RT Re-assert** - `comatoze_sf_rt` service maintains SurfaceFlinger priority FIFO continuously
- **Boot Detection** - boost starts automatically after `sys.boot_completed=1`
- **Config Persistence** - all settings saved in `/data/adb/touchboost/config.sh` and upgraded from previous versions

## 🗑️ Uninstall
- Clean uninstall via `uninstall.sh`
- Cleans `config.sh`, logs, state files, and set props
