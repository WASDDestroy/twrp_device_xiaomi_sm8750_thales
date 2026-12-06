#!/system/bin/sh
# Asynchronous WLAN bring-up for SM8750 (cnss-peach + qca_cld3_peach_v2).
# Runs as a oneshot init service so module loading and wlan0 wait never block init.

LOGFILE="/tmp/recovery.log"
SYS="/tmp/sdlkm"
VD="/tmp/vdlkm"
FS="/sys/devices/platform/soc/b0000000.qcom,cnss-peach/fs_ready"

log() {
    echo "I:wifi-up: $*" >>"$LOGFILE"
}

log_err() {
    echo "E:wifi-up: $*" >>"$LOGFILE"
}

is_mounted() {
    grep -q " $1 " /proc/mounts
}

cleanup() {
    for m in "$SYS" "$VD"; do
        if is_mounted "$m"; then
            umount "$m" 2>/dev/null || umount -l "$m" 2>/dev/null
        fi
        rmdir "$m" 2>/dev/null
    done
}

trap cleanup EXIT

mod_loaded() {
    [ -d "/sys/module/$1" ] || grep -q "^$1 " /proc/modules
}

try_mount() {
    part="$1"
    dir="$2"
    slot="$(getprop ro.boot.slot_suffix)"
    mkdir -p "$dir"
    for dev in "/dev/block/by-name/${part}" \
               "/dev/block/mapper/${part}${slot}" \
               "/dev/block/mapper/${part}" \
               "/dev/block/bootdevice/by-name/${part}${slot}"; do
        [ -e "$dev" ] || continue
        for fstype in erofs ext4; do
            if mount -t "$fstype" -o ro "$dev" "$dir" 2>/dev/null; then
                return 0
            fi
        done
        if mount -o ro "$dev" "$dir" 2>/dev/null; then
            return 0
        fi
    done
    return 1
}

try_insmod_from_paths() {
    mod_name="$1"
    shift
    for path in "$@"; do
        [ -f "$path" ] || continue
        if /system/bin/insmod "$path" 2>/dev/null; then
            log "loaded $mod_name from $path"
            return 0
        fi
    done
    return 1
}

ensure_rfkill() {
    if mod_loaded rfkill; then
        return 0
    fi

    for path in /system_dlkm/lib/modules/*/kernel/net/rfkill/rfkill.ko \
                /system_dlkm/lib/modules/rfkill.ko; do
        [ -f "$path" ] || continue
        if /system/bin/insmod "$path" 2>/dev/null; then
            log "loaded rfkill from $path"
            return 0
        fi
    done

    if try_mount system_dlkm "$SYS"; then
        rf=""
        for candidate in "$SYS"/lib/modules/*/kernel/net/rfkill/rfkill.ko \
                         "$SYS"/lib/modules/rfkill.ko; do
            if [ -f "$candidate" ]; then
                rf="$candidate"
                break
            fi
        done
        if [ -z "$rf" ] && [ -d "$SYS/lib/modules" ]; then
            rf="$(find "$SYS/lib/modules" -name rfkill.ko 2>/dev/null | head -n 1)"
        fi
        if [ -n "$rf" ] && [ -f "$rf" ]; then
            if /system/bin/insmod "$rf" 2>/dev/null; then
                log "loaded rfkill from system_dlkm ($rf)"
            fi
        fi
        umount "$SYS" 2>/dev/null || umount -l "$SYS" 2>/dev/null
        rmdir "$SYS" 2>/dev/null
    fi

    if ! mod_loaded rfkill; then
        log_err "failed to load GKI-signed rfkill.ko"
        return 1
    fi
    return 0
}

ensure_cfg80211() {
    if mod_loaded cfg80211; then
        return 0
    fi

    try_insmod_from_paths cfg80211 \
        /tmp/vendor/lib/modules/cfg80211.ko \
        /tmp/vendor_dlkm/lib/modules/cfg80211.ko \
        /lib/modules/cfg80211.ko \
        /vendor/lib/modules/cfg80211.ko \
        /vendor_dlkm/lib/modules/cfg80211.ko && return 0

    if try_mount vendor_dlkm "$VD"; then
        try_insmod_from_paths cfg80211 "$VD/lib/modules/cfg80211.ko" && return 0
    fi

    if ! mod_loaded cfg80211; then
        log_err "failed to load cfg80211.ko"
        return 1
    fi
    return 0
}

ensure_fs_ready() {
    i=0
    while [ ! -e "$FS" ] && [ "$i" -lt 50 ]; do
        sleep 0.1
        i=$((i + 1))
    done
    if [ -e "$FS" ]; then
        chmod 0222 "$FS" 2>/dev/null
        if echo 1 >"$FS" 2>/dev/null; then
            log "cnss-peach fs_ready set"
        else
            log_err "failed to write $FS"
        fi
    else
        log_err "fs_ready node missing: $FS"
    fi
}

ensure_qca_cld3() {
    if mod_loaded qca_cld3_peach_v2; then
        return 0
    fi

    try_insmod_from_paths qca_cld3_peach_v2 \
        /tmp/vendor/lib/modules/qca_cld3_peach_v2.ko \
        /tmp/vendor_dlkm/lib/modules/qca_cld3_peach_v2.ko \
        /vendor/lib/modules/qca_cld3_peach_v2.ko \
        /vendor_dlkm/lib/modules/qca_cld3_peach_v2.ko && return 0

    if is_mounted "$VD" || try_mount vendor_dlkm "$VD"; then
        try_insmod_from_paths qca_cld3_peach_v2 "$VD/lib/modules/qca_cld3_peach_v2.ko" && return 0
    fi

    if ! mod_loaded qca_cld3_peach_v2; then
        log_err "failed to load qca_cld3_peach_v2.ko"
        return 1
    fi
    return 0
}

ensure_rfkill || exit 1
ensure_cfg80211 || exit 1
ensure_fs_ready
ensure_qca_cld3 || exit 1

i=0
while [ ! -e /sys/class/net/wlan0 ] && [ "$i" -lt 150 ]; do
    sleep 0.1
    i=$((i + 1))
done

if [ -e /sys/class/net/wlan0 ]; then
    log "wlan0 is up"
    setprop twrp.wifi.driver.ready true
    exit 0
fi

log_err "timed out waiting for /sys/class/net/wlan0"
exit 1
