# Rakkashin Kernel for myron

Custom GKI kernel for **myron — POCO F8 Ultra / Redmi K90 Pro Max**
(Snapdragon 8 Elite Gen 5, `android16-6.12`: 6.12.113 for HyperOS 4, 6.12.23 for
HyperOS 3) with KernelSU-Next and
the full Rakkashin Kernel feature set, controlled from a KernelSU WebUI.
A port of [Rakkashin Kernel](https://github.com/Goubata/Rakkashin-Kernel)
(6.12, made for the Motorola avr): every feature and profile works the same.

by **Rakkashin Goubata**

> 日本語の説明は[下](#日本語)にあります。

## Firmware

Works on any myron firmware: HyperOS 3 (Android 16) and HyperOS 4
(Android 17), every region (Global, EEA, China, ...).

The two use different GKI kernel ABIs (KMI generations): HyperOS 3 runs
6.12.23-android16-**5**, HyperOS 4 6.12.69-android16-**6**, and vendor
modules only load on a kernel of their own generation. So there are two
kernels, built from the same Rakkashin features:

| Branch | KMI | Base | For |
|---|---|---|---|
| `main` | 6 | android16-6.12 GKI 6.12.93 + stable to 6.12.113 | HyperOS 4 and later |
| `kmi5` | 5 | android16-6.12 GKI 6.12.23 (5a0e85dd9db0), the HyperOS 3 GKI | HyperOS 3 |

The AnyKernel3 zip carries both. It reads the kernel installed on the phone
(a stock GKI names its generation in its release, a Rakkashin kernel in its
version) and flashes the matching one, replacing only the kernel of the
boot image already there.

- Every symbol CRC that the vendor_boot, vendor_dlkm and system_dlkm
  modules need was checked against the builds: HyperOS OS3.0.301 Global
  with `kmi5`; OS4.0.2 Global, OS4.0.3 EEA and OS4.0.8 China with `main`.
- The stock GKI module signing certs of those builds are trusted. For other
  firmware (each GKI build has its own key), stock GKI modules are still
  recognised by name and load as GKI modules.
- zram and zsmalloc are built in (lz4 + zstd recompression). The vendor's
  own zram.ko, zsmalloc.ko and node_cache.ko are reported as already
  loaded, so neither Android nor recovery trips over them.
- `android_arch_task_struct_size` (vendor data in `task_struct`, 512 on
  HyperOS 3, 1024 on HyperOS 4) is accepted up to 1280.

## Features

**Root**
- KernelSU-Next v3.4.2 (no SUSFS: it broke Chrome and every WebUI on this device)

**Base**
- `main`: android16-6.12 GKI at 6.12.93 (Google's tree, KMI-stable), plus Linux
  stable up to 6.12.113 commit by commit wherever it keeps the KMI and the
  files aren't ones Google maintains itself (those follow Google's merges).
  Every kernel symbol CRC the stock vendor/system modules need is checked
  (see Firmware above). `kmi5`: the HyperOS 3 GKI (6.12.23) with the same
  Rakkashin features and backports.
- Efficiency backports from Linux 7.3 (nohz, timers, block merge) and from
  Sultan's Pixel kernel (freezer timeout, kernfs/SELinux allocation-free
  paths, unbound RCU GP workers, no idle entry with work pending).

**Profiles** — `/sys/kernel/avr_profile/mode`, switched from the WebUI

| | CPU frequency | PELT | Launch boost | Thread boost | Sched slice | Writeback | Background apps |
|---|---|---|---|---|---|---|---|
| battery | Energy Model efficiency knee; demand-matched when not touched | 32 ms | gentle (62%) | off | 2× | 30 s | heavily limited |
| smart balanced | demand-matched (≤80%) while not touched, 100% on touch | 16 ms | full | off | stock | 15 s | capped at 50% |
| performance | floor 30% while touched | 8 ms | full | +15% | 0.7× | 15 s | stock |
| game | floor 50% | 8 ms | full | +25% | 0.7× | 15 s | limited |
| extreme | pinned at max; memory bus and GPU at top speed | 8 ms | full | +50% | stock | 15 s | 5% |

- **Extreme**: benchmark-grade. CPUs pinned at max frequency (no ramp-up
  between runs), memory/cache bus (bus_dcvs) and GPU (kgsl) held at top
  speed, foreground apps guaranteed 60% capacity, background 5%. Much more
  heat and drain; thermal limits still apply. Leaving Extreme restores the
  stock bus and GPU settings, so no other profile is affected.
- **Smart Balanced** (default): while nobody touches the screen the CPUs are
  capped at 80% (the least efficient top of the frequency range); an
  in-kernel touch handler lifts the cap the instant a finger lands, and app
  launches lift it too. Full speed while you interact, efficient otherwise.
  Works without the control module.
- **Demand-matched frequency**: while the screen isn't touched, Battery and
  Smart Balanced cap each cluster at the frequency its busiest CPU actually
  needs (measured utilization + 25%), re-evaluated every 20 ms from both
  PELT utilization and the busy time of the last tick. Rises at once, jumps
  by half when a CPU saturates at the cap, falls only after 100 ms of lower
  load. The vendor governor can no
  longer overshoot, so the same work runs at lower frequency and voltage.
- **Sustained performance** (WebUI toggle, off by default): thermal-aware.
  While the phone is cool, touch means full speed as usual. Once the skin
  temperature (the hotter of the front and back case thermistors,
  `display_therm` and `quiet_therm`) reaches the start temperature
  (default 40 °C, WebUI), the demand-matched CPU and GPU caps stay on while
  the screen is touched too, with headroom shrinking from 70% to 30% over the
  next 5 °C. Touched caps start from the top, jump back to the top as soon as
  a CPU is busy for a whole 20 ms tick at the cap (or the GPU is saturated),
  and only come down after a second of lower load, so frame bursts are not
  squeezed. The phone runs only as fast as the work needs exactly when heat
  builds up, so long sessions throttle less. Combine with per-app profiles
  to use it for chosen games only.
- **GPU efficiency**: the same idea for the GPU. `rk_gpud` (control module,
  `rakkashin/control-module/src/rk_gpud.c`) caps the GPU at the lowest kgsl
  frequency step that covers its measured load + 25% while the demand cap is
  live, rising at once and jumping halfway to the top when saturated (to the
  top while touched). kgsl refreshes its busy figure about once a second, so
  rk_gpud decides once per fresh reading against the clock averaged over the
  same time. It sleeps in poll() on `/sys/kernel/avr_profile/demand_active`
  (sysfs_notify; 0 off, 1 untouched, 2 touched) while inactive, so a touch
  lifts the GPU cap instantly.
- **Frame-aware (Encore FAS)**: every frame of the app in front is timed in
  the kernel (encore_fas by rem01project: a uprobe on
  `Surface::queueBuffer`, built in as `/dev/encore_fas`). A late frame, an
  overdue frame or a frame rate below its target raises at once each CPU
  cluster cap and the GPU cap that was actually holding it back, and that
  frequency becomes a learned floor (held 10 s, twice as long each time it
  is hit again, up to 2 min, then probed lower while frames stay on time).
  So the caps settle just above what each game needs instead of hunting
  around it, and a stutter the caps didn't cause costs no power. While
  frames are timed, the caps run with 10 points less headroom, since a late
  frame is caught at once. WebUI toggle, default on.
- **Learns each app**: while frames are timed, the headroom is trimmed a
  point every 5 s of on-time frames (up to 20) and given back 10 points the
  moment a cap holds a frame back, so each game settles at the least
  headroom it tolerates. Floors and trim are remembered for the last 8
  apps by UID, on the CPU (kernel) and GPU (rk_gpud) side.
- **OPP-exact caps**: demand caps are rounded up to the next real OPP (a
  cap between two OPPs used to mean the lower one) and never set below the
  cluster's most energy-efficient OPP from the Energy Model.
- **No hunting**: without frame timing too, the GPU cap remembers a step
  that saturated and checks every fall (at a lower clock the same work must
  look proportionally busier; clearly busier means frames stopped fitting),
  so it no longer flips between smooth and choppy.
- **Power limit**: keep battery drain under a set wattage (WebUI). CPU power
  is predicted every 20 ms from the Energy Model and the cap set to fit the
  budget left after non-CPU power, which a real battery reading calibrates
  each second.
- **Per-app profiles**: give any app its own profile; it applies while that app
  is in the foreground (decided in-kernel on cpuset attach, no polling).
- **Thread boost**: the heaviest foreground threads get a uclamp floor of
  their load plus headroom, so frequency is already up when frame work spikes.
- **App launch boost**: a freshly started app runs flat out until its launch
  work settles (0.3–2 s, adaptive).
- **Sched slice**: EEVDF base slice relative to stock; longer in battery
  (fewer context switches), shorter in performance/game (snappier).
- **Battery caps** come from the Energy Model: the highest frequency whose
  energy cost is within 25% of the most efficient state (50–85% of max).
- CPU limits use cpufreq frequency QoS, so thermal limits always win.

**Memory**
- Keep more apps in RAM: lmkd tuned for 12GB and 16GB, up to 64 cached apps
  (48 on the 12GB model)
- Two-stage zram: lz4 for speed (zram built in with an LZ4 backend; the stock
  module only has lzo/zstd), idle pages re-packed with zstd every 30 min.
  Every zram device is created with zstd as its recompression algorithm, so
  this works on a live swap device and alongside other zram tools.
- Earlier kswapd (`watermark_scale_factor` 50), no watermark boost,
  no swap readahead on zram, `vfs_cache_pressure` 50

**Storage / I/O**
- ADIOS I/O scheduler on the UFS LUNs (by Masahito Suzuki)
- LZ4 1.9.x fast decompression loop: faster reads from the EROFS system partitions
- f2fs: fast-path fsync for files with up to 20 dirty blocks

**Battery / latency**
- Boeffla wakelock blocker (RCU rewrite), with a wakelock list in the WebUI
- vmstat every 20 s, I/O stats and binder logging off, no fs sync on suspend,
  15 s writeback, power-efficient workqueues
- TCP BBR with fq_codel as the default qdisc, no slow start after idle,
  `tcp_notsent_lowat` 128K
- Tuned for the Oryon cores (`-mtune=oryon-1`; SM8850 has the same 6+2
  cluster layout as the original target)

**Compatibility**
- KMI-safe: export CRCs match the stock GKI, and the stock GKI module
  signing certificate is trusted, so stock vendor and system_dlkm modules load.
- `uname -r` reports the stock release string.

Frame timing: [encore_fas](https://github.com/rem01project/encore_fas)
(GPL-2.0, commit f408a00) by rem01project, built in unchanged except for a
hook that reports late frames to `avr_profile`.

Ported ideas from AGNi, NGK, Melt, LawRun and RealKing; original work for the profiles,
per-app switching, thread boost, launch boost and efficiency caps.

## Install

The AnyKernel3 zip ships arm64 `busybox`/`magiskboot` (from Magisk v30.7):
this SoC can't run the 32-bit tools stock AnyKernel3 includes.

1. Root with KernelSU-Next first (or have any way to flash a zip: Kernel
   Flasher, a custom recovery).
2. Flash `Rakkashin-Kernel-*-myron-AnyKernel3.zip` and reboot. It checks the
   device is myron, picks the kernel for your firmware, replaces only the
   kernel of the installed boot image, and installs the control module
   (Rakkashin Kernel Control) too. Flash it over the stock kernel or over
   an earlier Rakkashin kernel; on top of some other custom kernel it
   can't tell the firmware and stops.
3. Open the module's WebUI.

If the control module didn't get installed (the zip says so), install
`Rakkashin-Kernel-Control-*-myron.zip` as a module.

The `-boot.img` files are the same kernels in the stock boot image of one
firmware (named in the file); flash them with fastboot only on that
firmware.

Keep your stock `boot.img` (from your firmware package) to roll back with
`fastboot flash boot boot.img`.

## Diagnostics

`rk_diag.sh` (in the control module, `/data/adb/modules/rakkashin/rk_diag.sh`)
collects the kernel/module state and samples CPU and GPU caps for 10 s into
`/sdcard/RakkashinKernel/diag.txt`. Run it from Termux with root, leave the
screen untouched while it samples. Module scripts also log to
`/data/adb/rakkashin/rakkashin.log`.

## Build

```sh
. rakkashin/build-env.sh /path/to/out
export LLVM=-19                       # clang/lld 19, rustc 1.82, bindgen 0.69.5
cp rakkashin/rakkashin.config $KOUT/.config   # per branch (main / kmi5)
make -C $KSRC O=$KOUT olddefconfig
make -C $KSRC O=$KOUT -j$(nproc) \
     CLANG_AUTOFDO_PROFILE=$KSRC/gki/aarch64/afdo/kernel.afdo Image modules
# build branch kmi5 the same way into $KOUT5, then:
rakkashin/package.sh $KOUT /path/to/AnyKernel3 v3.2 [stock-boot.img] $KOUT5
```

`rakkashin/rakkashin.config` is the full config (GKI defconfig as Kleaf
builds it, plus `arch/arm64/configs/myron_custom.fragment`).
`KBUILD_GENDWARFKSYMS_STABLE=1` (set by `build-env.sh`) is required: without it
symbol CRCs differ from the stock GKI and the phone will not boot. LTO must stay
off (`GENDWARFKSYMS` depends on `!LTO`). `rakkashin/repack_boot.py` swaps the
kernel into a stock boot image and refreshes its AVB hash footer.
KernelSU-Next v3.4.2 is in `drivers/kernelsu`.

Sources: `rakkashin/control-module/` (WebUI module),
`kernel/avr_profile.c` (the interface keeps its
`/sys/kernel/avr_profile` name, so the control module is the same), `kernel/rk_tboost.c`, `kernel/launch_boost.c`,
`drivers/base/power/boeffla_wl_blocker.c`.

## License

GPL-2.0, like the Linux kernel. See `COPYING`.

---

## 日本語

**myron（POCO F8 Ultra / Redmi K90 Pro Max）**向けのカスタム GKI カーネルです
（Snapdragon 8 Elite Gen 5、HyperOS 4 は 6.12.113、HyperOS 3 は 6.12.23）。avr 向け Rakkashin Kernel（6.12）の
機能をすべて移植しています。KernelSU-Next と、性能・効率・電池持ちのための
独自機能を入れています。設定は KernelSU の WebUI から行います。

**どのファームウェアでも動きます**: HyperOS 3（Android 16）/ HyperOS 4
（Android 17）、Global・EEA・中国版など地域を問いません。HyperOS 3 と 4 では
カーネルの ABI（KMI 世代 5 と 6）が違うため、カーネルを2つ（`kmi5` と `main`）
作り、AnyKernel3 の zip に両方入れています。zip は今入っているカーネルから
ファームを判別して合う方を入れ、boot イメージのカーネルだけを入れ替えます。
コントロールモジュールも同時に入ります（入らなかった時用に単体の zip も
配布しています）。OS3.0.301 Global、OS4.0.2 Global、OS4.0.3 EEA、OS4.0.8
中国版の全ベンダーモジュールでシンボルの CRC を照合済みです。

- **プロファイル**: バッテリー / スマートバランス / パフォーマンス / ゲーム / エクストリームを切り替えます。
- **アプリごとのプロファイル**: 設定したアプリが前面にある間だけ、そのプロファイルになります。
- **フレーム監視（Encore FAS）**: 前面のアプリが1枚描くたびに時刻を測り、カクつきを見つけたら、原因になった CPU や GPU の上限だけをすぐに上げて、その周波数を下限として覚えます。上限が原因でなければ何もしないので、電池を無駄にしません。
- **持続パフォーマンス**: 本体が温まってきたら（前面 `display_therm` と背面 `quiet_therm` の熱い方）、操作中も CPU と GPU を必要な分だけに抑えて、発熱による性能低下を防ぎます。涼しいうちは全開です。
- **スレッドブースト**: 前面アプリの重いスレッドに、先回りで性能の余裕を与えます。
- **起動ブースト**: アプリの起動直後だけ、CPU を全開にします。
- **アプリを多く残す**: 12GB / 16GB に合わせて lmkd を調整します。
- **zram 2段圧縮**: 速い lz4 と、詰め込みの zstd を組み合わせます。
- **wakelock ブロック**: WebUI の一覧から選べます。

**インストール**: 上の Install の手順と同じです。純正の `boot.img` は必ず保存しておいてください。

作者: **Rakkashin Goubata**
