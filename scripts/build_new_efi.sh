#!/bin/bash
# build_new_efi.sh —— 组装面向 macOS 26 Tahoe 的全新 EFI（OC 1.0.8 + 最新 kext）
# 可重复执行；本机定制件(SSDT/USB定制/变频数据/主题/三码)来自旧 EFI 备份
set -e
ROOT=~/hackintosh-b460i-mac26
OLD="$ROOT/efi-backup/original-20260830/EFI"
OC="$ROOT/tools/oc-1.0.8/X64/EFI"
STG="$ROOT/tools/_downloads/staging"
NEW="$ROOT/tools/_downloads/kexts-20261222/extracted"
SHDA="$ROOT/tools/_downloads/simplehda-v1.0.4-alpha/extracted/SimpleHDA-Tahoe-v1.0.4-RELEASE-alpha-0748ca7"
OUT="$ROOT/efi-new/tahoe-oc107/EFI"

rm -rf "$(dirname "$OUT")"
mkdir -p "$OUT/Boot" "$OUT/OC"/{ACPI,Drivers,Kexts,Tools,Resources}

# 1) OpenCore 1.0.8 主体
cp "$OC/BOOT/BOOTx64.efi" "$OUT/Boot/"
cp "$OC/BOOT/.contentFlavour" "$OC/BOOT/.contentVisibility" "$OUT/Boot/" 2>/dev/null || true
cp "$OC/OC/OpenCore.efi" "$OC/OC/.contentFlavour" "$OC/OC/.contentVisibility" "$OUT/OC/" 2>/dev/null || true

# 2) Drivers（精选：运行时/图形菜单/HFS/重置NVRAM/截图；HFS 用官方 OpenHfsPlus 替代旧闭源 HfsPlus）
for d in OpenRuntime OpenCanopy OpenHfsPlus ResetNvramEntry CrScreenshotDxe; do
  cp "$OC/OC/Drivers/$d.efi" "$OUT/OC/Drivers/"
done

# 3) Tools（排障用 UEFI Shell 与 SIP 工具）
cp "$OC/OC/Tools/OpenShell.efi" "$OC/OC/Tools/CsrUtil.efi" "$OUT/OC/Tools/"

# 4) ACPI：沿用本机 10 个 SSDT
cp "$OLD/OC/ACPI/"*.aml "$OUT/OC/ACPI/"

# 5) Kexts —— 2026-12-22 最新版（Dortania build-repo builds + lshbluesky fork）
cp -R "$NEW/Lilu-1.7.3-RELEASE/Lilu.kext" "$OUT/OC/Kexts/"
cp -R "$SHDA/SimpleHDA.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/DisplayAudio-0.0.10-RELEASE/DisplayAudio.kext" "$OUT/OC/Kexts/"
cp -R "$ROOT/tools/_downloads/displaybrightness-0.0.45/extracted/DisplayBrightness-0.0.45-RELEASE/DisplayBrightness.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/VirtualSMC-1.3.9-RELEASE/Kexts/VirtualSMC.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/VirtualSMC-1.3.9-RELEASE/Kexts/SMCProcessor.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/VirtualSMC-1.3.9-RELEASE/Kexts/SMCSuperIO.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/WhateverGreen-1.7.2-RELEASE/WhateverGreen.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/AppleALC-1.9.8-RELEASE/AppleALC.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/CPUFriend-1.3.1-RELEASE/CPUFriend.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/NVMeFix-1.1.4-RELEASE/NVMeFix.kext" "$OUT/OC/Kexts/"
cp -R "$STG/itlwm-v2.3.0-stable/itlwm.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/IntelBluetooth-2.5.4-RELEASE/IntelBluetoothFirmware.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/IntelBluetooth-2.5.4-RELEASE/IntelBTPatcher.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/BrcmPatchRAM-2.7.3-RELEASE/BlueToolFixup.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/BTLEAdvFixup-0.9.14-Tahoe/BTLEAdvFixup.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/ForbiddenItlwm-0.8.0-alpha.1-Tahoe/ForbiddenItlwm.kext" "$OUT/OC/Kexts/"
cp -R "$NEW/RestrictEvents-1.1.7-RELEASE/RestrictEvents.kext" "$OUT/OC/Kexts/"
cp -R "$STG/RealtekRTL8111-V3.0.0/RealtekRTL8111-V3.0.0/Release/RealtekRTL8111.kext" "$OUT/OC/Kexts/"

# 6) Kexts —— 沿用本机定制件（不可替换：端口映射/变频数据/显卡温度，无更新版本）
cp -R "$OLD/OC/Kexts/USBPorts.kext" "$OUT/OC/Kexts/"
cp -R "$OLD/OC/Kexts/CPUFriendDataProvider.kext" "$OUT/OC/Kexts/"
cp -R "$OLD/OC/Kexts/RadeonSensor.kext" "$OUT/OC/Kexts/"
cp -R "$OLD/OC/Kexts/SMCRadeonGPU.kext" "$OUT/OC/Kexts/"

# 7) Resources 主题资源（字体/图标/音频），跨 OC 版本兼容，沿用
ditto "$OLD/OC/Resources" "$OUT/OC/Resources"

# 8) 清理 FAT 复制产生的 AppleDouble 垃圾
find "$OUT" -name '._*' -delete
find "$OUT" -name '.DS_Store' -delete

echo "组装完成: $OUT"
