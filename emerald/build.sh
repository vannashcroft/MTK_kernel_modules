#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
#
# Build the external modules used by Xiaomi Emerald (MT6789) against an
# already built kernel output directory.
#
# usage: KERNEL_SRC=<kernel source> O=<kernel output> [OUT=<dir>] [MAKE=<make>]
#        emerald/build.sh [module...]
#
# The kernel must have been built with emerald_defconfig including modules, so
# that Module.symvers is complete. Pass the same ARCH, LLVM, CROSS_COMPILE and
# similar variables that were used for the kernel through the environment or
# MAKE. Sources are copied to OUT, the repository itself stays unmodified.
# Modules are built in dependency order: wmt has to precede the other
# connectivity modules and adaptor has to precede wlan.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
: "${KERNEL_SRC:?set KERNEL_SRC to the kernel source}"
: "${O:?set O to the kernel output directory}"
KERNEL_SRC=$(realpath "$KERNEL_SRC")
O=$(realpath "$O")
OUT=${OUT:-$O/emerald-modules}
MAKE=${MAKE:-make}
JOBS=${JOBS:-$(nproc)}
ALL="mali wmt adaptor bt gps fm wlan met fpsgo udc"

[ -s "$O/Module.symvers" ] || { echo "$O/Module.symvers is missing" >&2; exit 1; }
mkdir -p "$OUT"
OUT=$(realpath "$OUT")
rsync -a --exclude=.git "$ROOT/" "$OUT/"

C=$OUT/connectivity
WMT=$C/common/Module.symvers
ADAPTOR=$C/wlan/adaptor/Module.symvers

# kbuild <directory> <extra symvers> [variables...]
kbuild() {
	local dir=$1 syms=$2
	shift 2
	echo "== ${dir#"$OUT"/}"
	$MAKE -j"$JOBS" -C "$KERNEL_SRC" O="$O" M="$dir" MTK_MODULES_ROOT="$OUT" \
		KBUILD_EXTRA_SYMBOLS="$syms" "$@" modules
}

build_mali() {
	local ddk=$OUT/gpu/gpu_mali/mali_valhall/mali-r32p1/drivers
	kbuild "$ddk/base/arm/memory_group_manager" "" \
		CONFIG_MALI_MEMORY_GROUP_MANAGER=y
	kbuild "$ddk/base/arm/protected_memory_allocator" "" \
		CONFIG_MALI_PROTECTED_MEMORY_ALLOCATOR=y
	kbuild "$ddk/gpu/arm/midgard" "" MTK_PLATFORM_VERSION=mt6789 \
		LOCAL_MTK_GPU_VERSION=mali_valhall_r32p1_mt6789 BUILD_RULE=OOT
}

build_wmt() {
	kbuild "$C/common" "" MTK_PLATFORM=mt6789 \
		TARGET_BOARD_PLATFORM_WMT=mt6789 MTK_PLATFORM_WMT=mt6789
}

build_adaptor() {
	kbuild "$C/wlan/adaptor" "$WMT" MODULE_NAME=wmt_chrdev_wifi CONNAC_VER=1_0
}

build_bt() {
	kbuild "$C/bt/mt66xx/wmt" "$WMT" BT_PLATFORM=6789
}

build_gps() {
	kbuild "$C/gps/gps_stp" "$WMT" \
		AUTOCONF_H="$O/include/generated/autoconf.h"
}

build_fm() {
	kbuild "$C/fmradio" "$WMT" CFG_FM_PLAT=mt6789
}

build_wlan() {
	kbuild "$C/wlan/core/gen4m" "$WMT $ADAPTOR" \
		CONFIG_MTK_COMBO_WIFI_HIF=axi MTK_COMBO_CHIP=SOC2_1X1 \
		WLAN_CHIP_ID=6789 WIFI_IP_SET=1 MTK_WLAN_SERVICE=yes \
		MODULE_NAME=wlan_drv_gen4m_6789 CONFIG_MTK_PLATFORM=mt6789 \
		MTK_ANDROID_WMT=y MTK_ANDROID_EMI=y
}

build_met() {
	local met=$OUT/met_drv_v3 api
	kbuild "$met" ""
	for api in gpu gpu_adv vcore backlight emi sspm mcupm ipi scmi; do
		kbuild "$met/met_api/met_${api}_api" "$met/Module.symvers"
	done
}

build_fpsgo() {
	kbuild "$OUT/fpsgo_cus" ""
}

build_udc() {
	kbuild "$OUT/udc" ""
}

for m in ${*:-$ALL}; do
	declare -F "build_$m" >/dev/null || { echo "unknown module $m" >&2; exit 1; }
	"build_$m"
done
