# 10 · DisplayBrightness 0.0.45 —— 外接显示器亮度控制（2026-12-22 追加）

## 结论

有。**同一个作者 Xiaoheixu 还写了 `DisplayBrightness`**：一个 OpenCore 加载的 Lilu 插件，给兼容的外接显示器加 macOS 原生亮度控制（系统设置 → 显示器 / 控制中心 / 键盘亮度键），底层通过 DDC/CI 调显示器硬件亮度。与 DisplayAudio 是同一套思路的姊妹插件。

- 仓库：https://github.com/Xiaoheixu/DisplayBrightness
- 最新版：**0.0.45**（2026-11-21）
- 下载：`DisplayBrightness-0.0.45-RELEASE.zip`（sha256 d73e960c62a275b65d01a207e54d66e896be6d57228ae5f3e304690094e3f7b4）
- 依赖：x86_64 macOS · OpenCore · **Lilu 1.7.3 或更高**（与 DisplayAudio 同，当前 Lilu 1.7.3 已满足）

## 本机兼容性核对

- 系统 26.7.5 (25G5511b)，Darwin 25.6.0 → 主次版本 25.6，与插件 Tahoe 参考配置（26.7.2 / 25G332 / Darwin 25.6）一致
- `kmutil showloaded` 的 `com.apple.iokit.IOGraphicsFamily` UUID = `74AA6483-8AB4-3A94-8143-5E306C16D7DA`
  与插件 `driver/src/ImageGate.hpp` 的 Tahoe profile 期望 UUID 逐字节一致 → 运行时 UUID 检查通过
- Tahoe 自动启用，**无需 boot-arg**（`-dbcompat` 只给 Ventura/Sonoma/Sequoia）
- 前提：显示器 OSD 里 DDC/CI 开关需开启；扩展坞/转接器/KVM/显示模式可能影响 I²C 通路

## 已做改动

- 新增 `efi-new/tahoe-oc107/EFI/OC/Kexts/DisplayBrightness.kext`（0.0.45 RELEASE）
- `Kernel → Add` 在 `DisplayAudio.kext` 之后、`VirtualSMC.kext` 之前新增条目：
  - BundlePath `DisplayBrightness.kext`
  - ExecutablePath `Contents/MacOS/DisplayBrightness`
  - PlistPath `Contents/Info.plist`
  - Enabled true · MinKernel 25.0.0 · MaxKernel 25.99.99
  - Comment `v0.0.45 external display DDC/CI brightness (needs Lilu 1.7.3+)`
- `ocvalidate 1.0.8` → No issues found
- 回退：把该 Kernel → Add 条目的 Enabled 改 false（或删掉 kext）即可，无其它依赖

## 参数速查（上游 README）

- `-dboff` 禁用；`-dbcompat` 兼容旧 macOS；`-dbbootlog` 启动日志；`-dbnoddc` 跳过 DDC 探测；`-dbgetonly` 只读探测；`-dbtrace` 详日志
- 数值调参：`dbslots=N`(1–8) / `dbcoalesce=N`(50–500ms) / `dbsettle=N`(50–500ms) / `dbreply=N`(40–200ms) / `dbretries=N`(0–2) / `dbbootwindow=N`(5–60s) / `dbbootinterval=N`(1000–5000ms)
- HDR/模式切换恢复：`-dbhdr`、`-dbhdrtrace`、`dbhdrdelay=N`、`dbhdrwindow=N`
- 排障报告：加 `-dbbootlog` 重启后运行 release 包里 `ExportBootLog.command`（与 `diagnostic-filter.awk` 同目录）

> 上游自称 experimental（Lilu 插件、直接 DDC/CI 写硬件亮度），先备份 EFI、可先用 U 盘试。工作记录见 `diagnostics/2026-12-22-displaybrightness-check.txt`。

## 部署状态（2026-12-22 00:32）

已随同之前的两批改动写入内置盘 ESP（`/Volumes/NO NAME/EFI`，249 文件与 staging 一致，`ocvalidate 1.0.8` 零问题）；
部署时 `PlatformInfo` 用 ESP 原有实机值（仓库值脱敏）。备份 / 回退见 `diagnostics/2026-12-22-esp-deployment.txt`。
