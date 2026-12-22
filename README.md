# hackintosh-b460i-mac26

七彩虹 B460I + i5-10400 + RX 6800 黑苹果工作区：从 macOS 13 迁移到 **macOS 26 Tahoe (26.7.5 / 25G5511b)**，并根治了"开机有概率黑屏卡死"问题。[English](README.en.md)

> 2026-08-31 更新：黑屏问题已根治。当时运行 macOS Tahoe 26.6.2，引导 OpenCore **1.0.7**，内置盘与 U盘 ESP 均为同一套新 EFI，多次重启验证 100% 成功。

> 2026-12-22 更新：WiFi 切 ForbiddenItlwm 0.8.0-alpha.1（AWDL 隔空投送，配 BTLEAdvFixup 0.9.14）；新增 DisplayAudio 0.0.10、DisplayBrightness 0.0.45；全量 kext 升级（Lilu 1.7.3 等）；OpenCore 1.0.8；补 SimpleHDA 1.0.4-alpha 恢复板载 ALC662 模拟音频。详见 [docs/09-2026-12-22-ForbiddenItlwm-DisplayAudio-升级记录.md](docs/09-2026-12-22-ForbiddenItlwm-DisplayAudio-升级记录.md)；[DisplayBrightness 说明](docs/10-2026-12-22-DisplayBrightness-外接显示器亮度.md)。
> 2026-12-22 晚补充（外接显示器亮度）：DisplayBrightness 0.0.45 已能通过 DDC/CI 调 GX321UR 与 Redmi 27 NU 的硬件亮度，但插件的启动期 DDC 探测要到开机约 **86 秒**才完成，晚于 CoreBrightness 的开机扫描（约 17 秒），系统因此不会建立亮度模块——表现为**开机后约 90 秒内没有亮度滑杆、F1/F2 无效，之后自动出现**。已用 `deploy/` 下的守护脚本（`local.displaybrightness.refresh` + `displaybrightness-refresh.sh`，探测发布完成后重启 `corebrightnessd`）过渡；上游 [issue #10](https://github.com/Xiaoheixu/DisplayBrightness/issues/10) / [PR #11](https://github.com/Xiaoheixu/DisplayBrightness/pull/11) 的修复发版后可卸载。细节见 [docs/10-2026-12-22-DisplayBrightness-外接显示器亮度.md](docs/10-2026-12-22-DisplayBrightness-外接显示器亮度.md)。
> 调研补充：AMD ROCm/HIP 在 macOS 无可用驱动（ROCm 官方只支持 Linux/Windows，社区项目均为 Apple Silicon 雷电 eGPU）——见 [docs/13-2026-12-22-AMD-ROCm-HIP-macOS调研.md](docs/13-2026-12-22-AMD-ROCm-HIP-macOS调研.md)。


## 机器配置

| 部件 | 型号 |
|---|---|
| 主板 | 七彩虹 B460I GAMING (mini-ITX) |
| CPU | Intel i5-10400 (Comet Lake) |
| GPU | AMD Radeon RX 6800 16GB (Navi 21) |
| WiFi/BT | Intel AX200 |
| 系统 | macOS Tahoe 26.7.5 (25G5511b) |
| 引导 | OpenCore 1.0.8 |

## 问题：开机有概率黑屏卡死

**现象**：开机 verbose 跑约 35 秒后画面消失，机器挂住不重启；有时又能正常进系统。断电重开可复现，与冷热无关。

**诊断过程**（详见 [diagnostics/findings.md](diagnostics/findings.md)）：

1. 挂载内置盘与 U盘两块 ESP，采集全部 OpenCore 日志（13 + 7 份）、NVRAM 全量导出、54 份 DiagnosticReports，并把 4 份内核 panic 解码全文。
2. 发现所有 OC 日志都正常止于 `EXITBS:START`——OC 引导阶段没问题，故障在**内核阶段**。
3. 关键证据链：**4 次 panic 全部发生在走内置盘旧 EFI（OC 0.9.1）的开机，6 次成功全部走 U盘新 EFI（OC 1.0.7）**——故障与引导哪套 EFI 强相关。
4. 解码 panic 回溯实锤根因：
   ```
   AMDRadeonX6000_AmdRadeonControllerNavi2::start
     → doGddr6LongTraining → doGPUPanic → panic
   ```
   即 **RX 6800 (Navi 21) GDDR6 显存长训练失败**。`debug=0x100` 让 panic 停住不重启，而此时屏幕尚未点亮，所以表现为"黑屏挂死"。

### 发现的问题清单

| # | 问题 | 定性 |
|---|---|---|
| 1 | 内置盘 ESP 仍是旧 Ventura EFI（OC 0.9.1 / Lilu 1.6.4 / WEG 1.6.4 / SecureBootModel=j185f），与 U盘新 EFI 并存，选错引导路径即触发 GDDR6 训练 panic | **根因** |
| 2 | 多份文档承诺 `ResizeAppleGpuBars=0`，但实际三份 config 均无此键，而 BIOS Re-Size BAR 开启——Navi 显卡训练 panic 的已知风险因子 | 已修复 |
| 3 | panic 回传变量 `aapl,panic-info` 为空（macOS 26 改存 `AAPL,PanicInfo000K`），取证脚本需按新变量取 | 已适配 |
| 4 | bluetoothd 反复 EXC_GUARD 崩溃（50+ 次/日，Intel 蓝牙固件握手异常） | 非致命，观察中 |
| 5 | 一次 shutdown_stall（关机卡住被强断） | 偶发，与黑屏无关 |
| 6 | 挂载/写 ESP 需管理员授权，`sudo -n` 不可行，需 osascript GUI 授权 | 环境约束 |

## 解决方案（已全部实施）

1. **内置盘 ESP 回填 OC 1.0.7 新 EFI**：`efi-new/tahoe-oc107/EFI` 经 ocvalidate 零问题后 `ditto` 部署到 disk0s1，与 U盘 ESP `diff -rq` 完全一致；旧 EFI 备份经机主确认后删除。"选错引导路径就黑屏"的隐患随之消除。
2. **`NVRAM → Add → 7C43…9F82 → ResizeAppleGpuBars = 8`**：机主选定 8GB BAR（匹配 RX 6800 的 16G 显存），已写入仓库/内置盘/U盘三处 config 并同步进生成脚本 `scripts/build_tahoe_config.py`，`ocvalidate 1.0.7` 零问题。该值在重启时由 OC 写入 NVRAM 生效。
3. **保留完整可观测性**：`-v` 跑码、`ApplePanic`、`Target=67`（OC 日志落 ESP 根）、`debug=0x100`、`agdpmod=pikera`、`-ibtcompatbeta revpatch=sbvmm`（Tahoe 蓝牙/OTA）。

**验证结果**：替换后多次重启，全部从内置盘新 EFI 引导，无一次黑屏/panic。

### 若复发 GDDR6 训练 panic（回退预案）

- 进 BIOS 关闭 Re-Size BAR，或将 PCIe 锁 Gen3（硬件级显存训练兼容性，与 EFI 无关的残余概率）。
- 引导基线仍在仓库：`efi-backup/original-20260830/`（macOS 13 时代完整 EFI）。

### 克隆使用前必做（重要）

仓库内 config 的 `PlatformInfo → Generic` 四项已替换为占位符（本机隐私脱敏），**直接拿去引导会出问题**，部署前必须自行补齐：

1. **生成自己的 SMBIOS**：用 [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS)（或 OpenCore Auxiliary Tools）生成，机型选 **iMac20,1**（对应 i5-10400 + B460），填入 `SystemSerialNumber`、`SystemUUID`、`MLB`。
2. **ROM**：填你自己有线/无线网卡的 MAC 地址（base64 格式，6 字节）。
3. **部署**：挂载目标盘 ESP（`diskutil mount diskXs1`），把 `efi-new/tahoe-oc107/EFI` 拷到 ESP 根目录；改动过 config 先跑 `tools/oc-1.0.8/Utilities/ocvalidate/ocvalidate`，零问题再上。
4. **BIOS**：本机因 RX 6800 GDDR6 训练 panic 设了 `ResizeAppleGpuBars=8`（config 内）；显卡显存不同请按需调整该值，或在 BIOS 直接关闭 Re-Size BAR。
5. **WiFi/蓝牙**：Intel AX200，WiFi 现役走 **ForbiddenItlwm 0.8.0-alpha.1**（原生 `airportd` 接口，支持 AWDL 隔空投送，不需要 HeliPort；`efi-new/companion/HeliPort-v1.5.0.dmg` 只是旧 itlwm 方案的备用），蓝牙走 IntelBluetoothFirmware + BlueToolFixup + BTLEAdvFixup（均已随 EFI）。
6. **调试开关**：`-v`（verbose 跑码）、`Target=67`（OC 日志落 ESP）、`ApplePanic`、`debug=0x100` 均为开启状态，日常使用建议关闭以加快开机。

> 说明：本机内置盘/U盘 ESP 上跑的是真实标识的 config（机器要正常引导），仓库副本是脱敏占位符版本——两者除 PlatformInfo 外完全一致。

## 目录结构

```
hackintosh-b460i-mac26/
├── README.md / README.en.md          # 本文件（中/英）
├── AGENT_README.md                   # 交接 U盘用：外部诊断 Agent 上手指南
├── hardware/01-硬件清单.md            # 硬件型号/ID/驱动方式总表
├── efi-backup/original-20260830/     # macOS13 时代 EFI 完整只读基线（回滚用）
├── efi-new/tahoe-oc107/EFI/          # ★ 现役 EFI 源（= 内置盘 ESP = U盘 ESP；PlatformInfo 为占位符，见上节）
│   └── companion/HeliPort-v1.5.0.dmg # AX200 旧 itlwm 方案的 WiFi 工具（现役 ForbiddenItlwm 不需要）
├── docs/                             # 02-08：config 导出/diff/升级评估/EFI 说明/装机步骤/交接手册
├── diagnostics/                      # 黑屏取证档案
│   ├── findings.md                   # ★ 三轮诊断记录（根因/改动/验证）
│   ├── opencore/                     # 双 ESP 的 OC 日志（from-usb 13 份 / from-internal 7 份）
│   ├── nvram/                        # NVRAM 全量导出
│   ├── panic/                        # 54 份 DiagnosticReports + 4 份 panic 解码全文
│   └── sysdiagnose/                  # 系统诊断包
├── deploy/                           # 系统侧补丁：displaybrightness-refresh.sh + LaunchDaemon（开机刷新亮度）
├── scripts/                          # config 分析/补丁/构建脚本（全部可复现）
└── tools/                            # OC 0.9.1/1.0.7/1.0.8、ProperTree（二进制不入库）
```

## 相关文档

- [docs/06-Tahoe全新EFI说明.md](docs/06-Tahoe全新EFI说明.md) — 新 EFI 组件/参数/风险
- [docs/07-全新安装macOS26完整步骤.md](docs/07-全新安装macOS26完整步骤.md) — 装机全流程
- [diagnostics/findings.md](diagnostics/findings.md) — 黑屏三轮诊断记录
- [docs/08-外部诊断Agent交接手册.md](docs/08-外部诊断Agent交接手册.md) — 取证规范与判定树

## Git 约定

改动即 commit（诊断分轮提交：`8aa74d2` 取证 → `84d0394` EFI 回填 → `75cbcbe` ResizeAppleGpuBars），可逐阶段回溯。仓库内 config 的 PlatformInfo（序列号/MLB/UUID/ROM）已替换为占位符，克隆使用前请用 GenSMBIOS 等工具生成自己的标识。

[![](https://img.shields.io/badge/powered_by-dsh-4D6BFE?style=flat-square&logo=deepseek&logoColor=white)](https://github.com/deepseek-ai/deepseek-harness)
