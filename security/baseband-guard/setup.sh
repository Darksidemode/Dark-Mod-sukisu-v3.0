#!/bin/sh
# Baseband-guard (BBG) wiring check for this kernel tree.
#
# The BBG sources are vendored here (byte-identical copy of
# vc-teahouse/Baseband-guard @ 48d9fdea643bcb41d204541400e9d8656b97a54f),
# so this script never downloads or patches sources. It only verifies the
# kbuild wiring and, with --apply, adds the wiring lines that are missing.
#
# Usage: sh security/baseband-guard/setup.sh [--apply]
# Exit:  0 = wired, 1 = incomplete, 2 = bad usage.

set -eu

SRC_DIR='security/baseband-guard'
KCONFIG_LINE='source "security/baseband-guard/Kconfig"'
MAKEFILE_LINE='obj-$(CONFIG_BBG) += baseband-guard/'
MAKEFILE_GREP='obj-\$(CONFIG_BBG)[[:space:]]*+=[[:space:]]*baseband-guard/'

usage() {
	cat <<'EOF'
Usage: sh security/baseband-guard/setup.sh [--apply]

Checks that Baseband-guard (BBG) is wired into this kernel tree:

  * vendored sources present in security/baseband-guard/
  * security/Makefile descends into security/baseband-guard/
  * security/Kconfig sources security/baseband-guard/Kconfig
  * CONFIG_BBG=y present in arch/arm64/configs/veux_defconfig
  * CONFIG_LSM contains baseband_guard (BBG's own Makefile aborts the build
    otherwise; the Security Kconfig defaults append it automatically when
    CONFIG_BBG=y)

--apply: append the missing kbuild wiring lines (safe to re-run, it never
         touches kernel config files)
EOF
}

APPLY=0
for arg in "$@"; do
	case "$arg" in
	--apply) APPLY=1 ;;
	--help|-h) usage; exit 0 ;;
	*) echo "setup.sh: unknown argument: $arg" >&2; usage >&2; exit 2 ;;
	esac
done

find_root() {
	d=$(pwd)
	while [ "$d" != "/" ]; do
		if [ -f "$d/security/Kconfig" ] && [ -f "$d/security/Makefile" ]; then
			printf '%s\n' "$d"
			return 0
		fi
		d=$(dirname "$d")
	done
	return 1
}

KROOT=$(find_root) || {
	echo "setup.sh: no kernel tree found, run this from the kernel root" >&2
	exit 1
}

problems=0
ok()    { echo "[ok]   $1"; }
bad()   { echo "[!!]   $1"; problems=1; }
added() { echo "[+]    $1"; }
info()  { echo "[..]   $1"; }

check_sources() {
	for f in Kconfig Makefile baseband_guard.c baseband_guard.h \
		 blkdev_helper.c blkdev_helper.h kernel_compat.h sepatch.txt \
		 tracing/Makefile tracing/tracing.c tracing/tracing.h \
		 tracing/kernel_compat.h; do
		if [ -f "$KROOT/$SRC_DIR/$f" ]; then
			ok "$SRC_DIR/$f"
		else
			bad "$SRC_DIR/$f is missing"
		fi
	done
}

check_wiring() {
	if grep -q "$MAKEFILE_GREP" "$KROOT/security/Makefile"; then
		ok "security/Makefile: $MAKEFILE_LINE"
	else
		bad "security/Makefile: $MAKEFILE_LINE is missing"
	fi
	if grep -q "$KCONFIG_LINE" "$KROOT/security/Kconfig"; then
		ok 'security/Kconfig: source "security/baseband-guard/Kconfig"'
	else
		bad 'security/Kconfig: source "security/baseband-guard/Kconfig" is missing'
	fi
	if grep -q 'baseband-guard/baseband_guard.o' "$KROOT/security/Makefile"; then
		info "security/Makefile: vendored marker present, upstream setup.sh skips its own edit"
	else
		info "security/Makefile: no vendored marker, upstream setup.sh would append its own line"
	fi
}

check_configs() {
	if grep -q '^CONFIG_BBG=y' "$KROOT/arch/arm64/configs/veux_defconfig" 2>/dev/null; then
		ok "arch/arm64/configs/veux_defconfig: CONFIG_BBG=y"
	else
		bad "arch/arm64/configs/veux_defconfig: CONFIG_BBG=y not found"
	fi
	if [ -f "$KROOT/arch/arm64/configs/veux_defconfig" ] && \
	   grep -q '^CONFIG_LSM=' "$KROOT/arch/arm64/configs/veux_defconfig"; then
		if grep -q 'baseband_guard' "$KROOT/arch/arm64/configs/veux_defconfig"; then
			ok "veux_defconfig: CONFIG_LSM lists baseband_guard"
		else
			bad "veux_defconfig: CONFIG_LSM must end with baseband_guard"
		fi
	else
		info "veux_defconfig: CONFIG_LSM unpinned, Security Kconfig appends baseband_guard when CONFIG_BBG=y"
	fi
	for cfg in "$KROOT/.config" "$KROOT/out/.config"; do
		[ -f "$cfg" ] || continue
		if grep -q '^CONFIG_BBG=y' "$cfg" && ! grep -q 'CONFIG_LSM=.*baseband_guard' "$cfg"; then
			bad "${cfg#$KROOT/}: CONFIG_LSM lacks baseband_guard, add it and re-run make"
		else
			ok "${cfg#$KROOT/}: CONFIG_LSM lists baseband_guard"
		fi
	done
}

apply_fixes() {
	if ! grep -q "$MAKEFILE_GREP" "$KROOT/security/Makefile"; then
		printf '\n# Baseband-guard (BBG) - vendored sources in %s/.\n%s\n' \
			"$SRC_DIR" "$MAKEFILE_LINE" >> "$KROOT/security/Makefile"
		added "security/Makefile: appended $MAKEFILE_LINE"
	fi
	if ! grep -q "$KCONFIG_LINE" "$KROOT/security/Kconfig"; then
		awk '
			{ line[NR] = $0 }
			END {
				last = 0
				for (i = 1; i <= NR; i++)
					if (line[i] ~ /^endmenu/) last = i
				if (last == 0) last = NR + 1
				for (i = 1; i <= NR; i++) {
					if (i == last) {
						print "source \"security/baseband-guard/Kconfig\""
						print ""
					}
					print line[i]
				}
			}' "$KROOT/security/Kconfig" > "$KROOT/security/Kconfig.bbg.tmp"
		mv "$KROOT/security/Kconfig.bbg.tmp" "$KROOT/security/Kconfig"
		added "security/Kconfig: added the baseband-guard source line"
	fi
}

check_sources
check_wiring
check_configs

if [ "$APPLY" = 1 ]; then
	apply_fixes
	problems=0
	check_sources
	check_wiring
	check_configs
fi

if [ "$problems" = 1 ]; then
	echo "-- Baseband-guard: wiring is incomplete, see [!!] above"
	if [ "$APPLY" = 1 ]; then
		echo "-- Fix the items above manually, --apply only touches security/Makefile and security/Kconfig"
	else
		echo "-- Re-run with --apply to add the missing kbuild wiring lines"
	fi
	exit 1
fi

echo "-- Baseband-guard is wired correctly"
exit 0
