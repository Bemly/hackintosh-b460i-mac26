#!/bin/sh
# DisplayBrightness 开机亮度滑杆修复
#
# 背景：DisplayBrightness 0.0.45 在开机时先由 DisplayUpdateGuard 推迟 DDC 探测，
# 探测完成（本机约 86s 开机后）远晚于 CoreBrightness 的显示器扫描（约 17s），
# CoreBrightness 因此不建立亮度模块 → 系统设置/控制中心没有亮度滑杆、F1/F2 无效。
# 上游已确认（Xiaoheixu/DisplayBrightness issue #10 / #11），修复尚未发版。
#
# 做法：等插件的 DDC 探测发布完成后重启 corebrightnessd，让它重新扫描显示器。
# 用法：displaybrightness-refresh.sh [最长等待秒数，默认 300]
# 手动立即刷新：displaybrightness-refresh.sh 0

MAX="${1:-300}"
STEP=5
WAITED=0

while [ "$WAITED" -lt "$MAX" ]; do
	TOTAL=$(/usr/sbin/ioreg -w0 -l -c AppleDisplay 2>/dev/null | /usr/bin/grep -c '+-o AppleDisplay')
	READY=$(/usr/sbin/ioreg -w0 -l -c AppleDisplay 2>/dev/null | /usr/bin/grep -c 'DisplayBrightnessBootstrapState')
	if [ "${TOTAL:-0}" -gt 0 ] && [ "${READY:-0}" -ge "${TOTAL:-0}" ]; then
		break
	fi
	sleep "$STEP"
	WAITED=$((WAITED + STEP))
done

/usr/bin/killall corebrightnessd 2>/dev/null
/usr/bin/printf '%s refreshed corebrightnessd (waited %ss, displays %s/%s published)\n' \
	"$(/bin/date '+%F %T')" "$WAITED" "${READY:-0}" "${TOTAL:-0}" \
	>> /var/log/displaybrightness-refresh.log 2>/dev/null
exit 0
