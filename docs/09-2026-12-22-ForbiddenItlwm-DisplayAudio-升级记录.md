# 09 · 2026-12-22 升级记录：ForbiddenItlwm 隔空投送 + DisplayAudio + 全量最新版

> 执行日期：2026-12-22
> 当前系统：macOS 26.7.5（25G5511b）x86_64 · iMac20,1
> 基线：commit 2cf65c0（AirportItlwm 2.4.0-alpha 原生 WiFi）

## 1. 本次改动

### 1.1 ForbiddenItlwm 隔空投送方案（0.8.0-alpha.1）

- 新增 `efi-new/tahoe-oc107/EFI/OC/Kexts/ForbiddenItlwm.kext`（0.8.0-alpha.1，Tahoe 构建）
- 新增 `efi-new/tahoe-oc107/EFI/OC/Kexts/BTLEAdvFixup.kext`（0.9.14，Tahoe 构建）
- `Kernel → Add`：`IntelBluetoothFirmware → BlueToolFixup → BTLEAdvFixup → ForbiddenItlwm`
  （BTLEAdvFixup 必须在 BlueToolFixup 之后；ForbiddenItlwm 替换 AirportItlwm）
- `AirportItlwm.kext` 条目 `Enabled=false`（文件保留作回退；不能与 ForbiddenItlwm 同载）
- `itlwm.kext` 条目保持 `Enabled=false`
- `IntelBTPatcher.kext` 条目 **必须** `Enabled=false`：它与 BTLEAdvFixup 钩同一函数，两个 Lilu 插件同载会 panic（上游 INSTALL.md 明确要求），BTLEAdvFixup 接替它的工作
- `boot-args` 追加 `-btleadv`（0.7.0-alpha.2 起唯一必需参数）
- `boot-args` 追加 `-itlawdlanybuild`：本机 26.7.5（25G5511b）不在上游已验证 build 白名单内（最新 0.8.0-alpha.1 只验到 25G429）；不加该 flag 驱动会退化为纯 Wi-Fi、AirDrop 关闭。`check-my-mac.pl` 本机结果：568 槽 vtable、1121/1121 import、bluetoothd 四处 pattern 全部匹配（**ABI 层完全匹配**，仅未被上游列入白名单）。该 flag 上游标注有 kernel panic 风险，先用 U 盘验证；建议把输出贴到上游 discussion #98 申请纳入。
- MinKernel 25.0.0 / MaxKernel 25.99.99（仅 Tahoe 段加载，遵循上游推荐）

### 1.2 DisplayAudio 0.0.10（HDMI / DisplayPort 原生音量、静音）

- 新增 `efi-new/tahoe-oc107/EFI/OC/Kexts/DisplayAudio.kext`（0.0.10 RELEASE，https://github.com/Xiaoheixu/DisplayAudio）
- `Kernel → Add` 放在 `Lilu.kext` 之后（第 2 位）
- **硬依赖：Lilu 1.7.3 或更高**（其 Info.plist `OSBundleLibraries: as.vit9696.Lilu = 1.7.3`）→ 全量升级时把 Lilu 从 1.7.2 升到 1.7.3
- Tahoe 无需额外 boot-arg（Sonoma/Sequoia 才要 `-dacompat`）；支持 Tahoe 25.6 参考 build 25G332
- MinKernel 25.0.0 / MaxKernel 25.99.99

### 1.3 全量升级（2026-12-22 最新）

| 组件 | 旧 | 新 | 来源 |
|---|---:|---:|---|
| Lilu | 1.7.2 | **1.7.3** | Dortania build-repo `Lilu-148494f`（2026-12-06） |
| VirtualSMC / SMCProcessor / SMCSuperIO | 1.3.7 | **1.3.9** | Dortania build-repo `VirtualSMC-99e1233` |
| WhateverGreen | 1.7.0 | **1.7.2** | Dortania build-repo `WhateverGreen-a73c6af` |
| AppleALC | 1.9.7 | **1.9.8** | Dortania build-repo `AppleALC-4058d69` |
| CPUFriend | 1.3.0 | **1.3.1** | Dortania build-repo `CPUFriend-30c7733` |
| NVMeFix | 1.1.3 | **1.1.4** | Dortania build-repo `NVMeFix-7561cc9` |
| RestrictEvents | 1.1.6 | **1.1.7** | Dortania build-repo `RestrictEvents-9265e78` |
| BlueToolFixup | 2.7.2 | **2.7.3** | Dortania build-repo `BrcmPatchRAM-18786ab` |
| IntelBluetoothFirmware / IntelBTPatcher | 2.5.1 | **2.5.4** | lshbluesky/IntelBluetoothFirmware v2.5.4 |
| ForbiddenItlwm | — | **0.8.0-alpha.1** | retropineaple/ForbiddenItlwm v0.8.0-alpha.1 Tahoe |
| BTLEAdvFixup | — | **0.9.14** | 同上传 v0.8.0-alpha.1 |
| DisplayAudio | — | **0.0.10** | Xiaoheixu/DisplayAudio v0.0.10 RELEASE |
| OpenCore | 1.0.7 | **1.0.8** | acidanthera/OpenCorePkg 1.0.8（官方 release） |

未动（已是最新/本机定制）：CPUFriendDataProvider 1.0.0、USBPorts 1.0、RadeonSensor 0.3.3、SMCRadeonGPU 0.3.3、RealtekRTL8111.kext 3.0.0（CFBundleVersion 3.0.4）、itlwm 2.3.0（disabled 留档）、AirportItlwm 2.4.0-alpha（disabled 留档）。

OpenCore 1.0.8 需要 `UEFI → Drivers` 每项补新键 `HideVerbose=false`（1.0.8 新增），已补齐；`ocvalidate 1.0.8` → **No issues found**。

### 1.4 兼容性备注（check_compat.sh 实测）

- macOS 26.7.5 (25G5511b) 尚未被 ForbiddenItlwm 官方白名单收录 → `-itlawdlanybuild`（见 1.1），仍建议 U 盘先行验证
- 蓝牙/Lilu/BlueToolFixup 依赖检查全部 OK；AX200 网卡 OK；bluetoothd 四处 pattern 匹配
- 国家码 ZZ（未学习）→ 149/44 暂时 listen-only，连上附近 WiFi 后会学习
- `PowerTimeoutKernelPanic=True` 会让 pf 把 QUIC 的 user-space 网络路径关掉（`net.filter_state=pf`, `enable_netagent=0`）→ 若本机 sleeping/电源状态稳定，可将 `Kernel → Quirks → PowerTimeoutKernelPanic=false` 以恢复（上游 check_compat.sh §7）
- `-itlawdlanybuild` 有 kernel panic 风险；未通过 `ocvalidate 1.0.8` 前不要部署

## 2. 校验

- `tools/oc-1.0.8/Utilities/ocvalidate/ocvalidate efi-new/tahoe-oc107/EFI/OC/config.plist` → **No issues found**（1.0.8）
- `plutil -lint` → OK
- `ocvalidate 1.0.7` 对 1.0.8 config 的 `HideVerbose` 报 5 个 issue 属预期（旧校验器不认新键）；新校验器 0 issue

## 3. 回退

- 回退上一版：`git revert` 本次 commit（上一版 2cf65c0：AirportItlwm 2.4.0-alpha 在编）
- 本次改动只动 `efi-new/tahoe-oc107/EFI` 的 OC 文件与 config；ESP 上机前先用 U 盘验证

## 4. 部署状态

本次只更新仓库 `efi-new/tahoe-oc107/EFI`（未挂载 ESP / 未部署；disk0s1 需管理员授权）。部署时：挂载 internal ESP 后，将整个 `efi-new/tahoe-oc107/EFI` 覆盖到 ESP 根目录（先备份现 ESP 的 `EFI/OC/config.plist`），先用 U 盘验证再写内置盘。
