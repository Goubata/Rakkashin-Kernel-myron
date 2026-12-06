#!/system/bin/sh
# Rakkashin Kernel: keep more apps in RAM (myron ships with 12GB or 16GB).
#   lmk.sh apply    relax lmkd and raise ActivityManager's cached-process cap
#   lmk.sh revert   restore the values saved by the first apply
#
# Stock thresholds are tuned for phones with far less RAM. With 12-16GB and
# the two-stage zram, apps can stay cached much longer before anything needs
# to be killed, so switching back to them doesn't cold-start. The cached app
# cap follows the RAM size: 64 on 16GB, 48 on 12GB, 32 below that.

STATE=/data/adb/rakkashin
SAVED=$STATE/lmk_saved
RP=$(command -v resetprop || echo /data/adb/ksu/bin/resetprop)

# prop  value-when-applied
PROPS="
ro.lmk.swap_free_low_percentage 5
ro.lmk.thrashing_limit 200
ro.lmk.psi_partial_stall_ms 150
ro.lmk.psi_complete_stall_ms 1000
"
MEM_KB=$(sed -n 's/^MemTotal: *\([0-9]*\).*/\1/p' /proc/meminfo)
if [ "${MEM_KB:-0}" -gt 14000000 ]; then CACHED=64
elif [ "${MEM_KB:-0}" -gt 10000000 ]; then CACHED=48
else CACHED=32; fi

# log to dmesg and to a file that survives the kernel ring buffer wrapping
log() {
	echo "rakkashin-lmk: $*" > /dev/kmsg
	mkdir -p /data/adb/rakkashin
	f=/data/adb/rakkashin/rakkashin.log
	[ -f "$f" ] && [ "$(wc -c < "$f")" -gt 65536 ] && mv -f "$f" "$f.old"
	echo "$(date '+%m-%d %H:%M:%S') lmk: $*" >> "$f"
}

apply() {
	if [ ! -x "$RP" ] && ! command -v resetprop >/dev/null; then
		log "resetprop not found, lmkd left unchanged"
		return 1
	fi
	mkdir -p "$STATE"
	if [ ! -s "$SAVED" ]; then
		echo "$PROPS" | while read -r p _; do
			[ -n "$p" ] && echo "$p $(getprop "$p")"
		done > "$SAVED"
		echo "@cached $(device_config get activity_manager max_cached_processes)" >> "$SAVED"
	fi
	echo "$PROPS" | while read -r p v; do
		[ -n "$p" ] && "$RP" -n "$p" "$v"
	done
	device_config put activity_manager max_cached_processes "$CACHED"
	setprop lmkd.reinit 1
	log "applied (cached apps $CACHED)"
}

revert() {
	[ -s "$SAVED" ] || return 0
	while read -r p v; do
		case "$p" in
		@cached)
			if [ -z "$v" ] || [ "$v" = null ]; then
				device_config delete activity_manager max_cached_processes
			else
				device_config put activity_manager max_cached_processes "$v"
			fi ;;
		"") ;;
		*)
			if [ -z "$v" ]; then "$RP" -n --delete "$p"; else "$RP" -n "$p" "$v"; fi ;;
		esac
	done < "$SAVED"
	setprop lmkd.reinit 1
	log "reverted"
}

case "$1" in
apply) apply ;;
revert) revert ;;
esac
