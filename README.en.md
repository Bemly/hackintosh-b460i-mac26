# hackintosh-b460i-mac26

Hackintosh workspace for a Colorful B460I + i5-10400 + RX 6800 build: migrated from macOS 13 to **macOS 26 Tahoe (26.7.5 / build 25G5511b)** and permanently fixed the "random black screen at boot" issue. [中文](README.md)

> Updated 2026-08-31: the black-screen issue is fixed. At that time the machine ran macOS Tahoe 26.6.2 with OpenCore **1.0.7**, with identical new EFI on both the internal disk ESP and the USB stick ESP. Verified across multiple reboots with a 100% success rate.

> Updated 2026-12-22: WiFi switched to ForbiddenItlwm 0.8.0-alpha.1 (AWDL AirDrop, with BTLEAdvFixup 0.9.14); DisplayAudio 0.0.10 and DisplayBrightness 0.0.45 added; all kexts upgraded (Lilu 1.7.3 etc.); OpenCore 1.0.8; SimpleHDA 1.0.4-alpha restores onboard ALC662 analog audio. See [docs/09-2026-12-22-ForbiddenItlwm-DisplayAudio-升级记录.md](docs/09-2026-12-22-ForbiddenItlwm-DisplayAudio-升级记录.md).
> Updated 2026-12-22 (later, external display brightness): DisplayBrightness 0.0.45 does drive hardware brightness over DDC/CI on both the GX321UR and the Redmi 27 NU, but its startup DDC probe only finishes ~**86 s** after boot — later than the CoreBrightness display scan (~17 s) — so no brightness module is created: **for the first ~90 s after boot there is no brightness slider and F1/F2 do nothing, then it appears by itself**. The `deploy/` LaunchDaemon (`local.displaybrightness.refresh` + `displaybrightness-refresh.sh`) restarts `corebrightnessd` once the probe has published; remove it once the upstream fix ([issue #10](https://github.com/Xiaoheixu/DisplayBrightness/issues/10) / [PR #11](https://github.com/Xiaoheixu/DisplayBrightness/pull/11)) ships. Details: [docs/10](docs/10-2026-12-22-DisplayBrightness-外接显示器亮度.md).
> Research note: no usable AMD ROCm/HIP driver for macOS (ROCm is Linux/Windows only; community projects are Apple Silicon + Thunderbolt eGPU only) — see [docs/13](docs/13-2026-12-22-AMD-ROCm-HIP-macOS调研.md).

## Hardware

| Part | Model |
|---|---|
| Motherboard | Colorful B460I GAMING (mini-ITX) |
| CPU | Intel i5-10400 (Comet Lake) |
| GPU | AMD Radeon RX 6800 16GB (Navi 21) |
| WiFi/BT | Intel AX200 |
| OS | macOS Tahoe 26.7.5 (25G5511b) |
| Bootloader | OpenCore 1.0.8 |

## The Problem: Random Black Screen at Boot

**Symptoms**: verbose boot ran for about 35 seconds, then the screen went dark and the machine hung without rebooting; other boots succeeded. Reproducible by power-cycling, unrelated to warm/cold state.

**Diagnosis** (full record in [diagnostics/findings.md](diagnostics/findings.md)):

1. Mounted both ESPs (internal disk + USB stick), collected all OpenCore logs (13 + 7 files), a full NVRAM export, and 54 DiagnosticReports, then decoded all 4 kernel panics.
2. Every OpenCore log ended normally at `EXITBS:START` — the bootloader stage was fine; the failure was in the **kernel stage**.
3. Key correlation: **all 4 panics happened on boots via the internal disk's OLD EFI (OC 0.9.1), all 6 successful boots went through the USB stick's new EFI (OC 1.0.7)** — the failure tracked which EFI was used.
4. The decoded panic backtrace pinned the root cause:
   ```
   AMDRadeonX6000_AmdRadeonControllerNavi2::start
     → doGddr6LongTraining → doGPUPanic → panic
   ```
   i.e. **GDDR6 memory long-training failure on the RX 6800 (Navi 21)**. `debug=0x100` kept the panic on screen-less hold instead of rebooting — which is exactly what "black screen hang" looked like.

### Issues Found

| # | Issue | Status |
|---|---|---|
| 1 | Internal disk ESP still held the old Ventura EFI (OC 0.9.1 / Lilu 1.6.4 / WEG 1.6.4 / SecureBootModel=j185f) alongside the USB stick's new EFI; picking the wrong boot path triggered the GDDR6 training panic | **Root cause** |
| 2 | Several docs promised `ResizeAppleGpuBars=0`, but the key was absent from all three configs while BIOS Re-Size BAR was enabled — a known risk factor for Navi training panics | Fixed |
| 3 | The panic return variable `aapl,panic-info` was empty (macOS 26 now stores `AAPL,PanicInfo000K`); forensics scripts must read the new variable | Adapted |
| 4 | bluetoothd repeatedly crashed with EXC_GUARD (50+/day, Intel Bluetooth firmware handshake issue) | Non-fatal, watching |
| 5 | One shutdown_stall (forced power-off after a stuck shutdown) | One-off, unrelated |
| 6 | Mounting/writing the ESP requires admin auth; `sudo -n` is not viable, osascript GUI prompt required | Environment constraint |

## Solutions (all applied)

1. **Replaced the internal disk ESP with the OC 1.0.7 EFI**: `efi-new/tahoe-oc107/EFI` passed `ocvalidate` with zero issues, then `ditto`-deployed to disk0s1; `diff -rq` against the USB stick ESP reported identical. The old EFI backup was deleted at the owner's request. The "wrong boot path → black screen" hazard is gone.
2. **`NVRAM → Add → 7C43…9F82 → ResizeAppleGpuBars = 8`**: owner chose an 8GB BAR (matching the RX 6800's 16GB VRAM). Written to all three configs (repo / internal ESP / USB ESP) and added to the generator script `scripts/build_tahoe_config.py`; `ocvalidate 1.0.7` passes with zero issues. OC writes the value into NVRAM at next boot.
3. **Full observability retained**: `-v` verbose, `ApplePanic`, `Target=67` (OC logs land on the ESP root), `debug=0x100`, `agdpmod=pikera`, `-ibtcompatbeta revpatch=sbvmm` (Tahoe Bluetooth/OTA).

**Verification**: after the swap, every reboot went through the internal disk's new EFI with zero black screens or panics.

### If the GDDR6 training panic ever recurs (fallback plan)

- Disable Re-Size BAR in BIOS, or lock PCIe to Gen3 (hardware-level memory-training compatibility, residual probability unrelated to the EFI).
- The macOS 13-era EFI baseline remains in-repo: `efi-backup/original-20260830/`.

### Before You Use This EFI (Important)

The `PlatformInfo → Generic` entries in the committed configs are placeholders (scrubbed for privacy) — **booting with them as-is will misbehave**. Fill in your own before deploying:

1. **Generate your own SMBIOS** with [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) (or OpenCore Auxiliary Tools), model **iMac20,1** (matches i5-10400 + B460), and fill in `SystemSerialNumber`, `SystemUUID`, `MLB`.
2. **ROM**: use your own wired/Wi-Fi card MAC address (base64, 6 bytes).
3. **Deploy**: mount the target ESP (`diskutil mount diskXs1`) and copy `efi-new/tahoe-oc107/EFI` to the ESP root. If you edited the config, run `tools/oc-1.0.8/Utilities/ocvalidate/ocvalidate` first — deploy only with zero issues.
4. **BIOS**: this machine sets `ResizeAppleGpuBars=8` in the config because of the RX 6800 GDDR6 training panic; adjust the value for your GPU's VRAM or disable Re-Size BAR in BIOS.
5. **WiFi/BT**: Intel AX200 — WiFi now runs **ForbiddenItlwm 0.8.0-alpha.1** (native `airportd` interface, AWDL AirDrop support, no HeliPort needed; `efi-new/companion/HeliPort-v1.5.0.dmg` is only a fallback for the old itlwm setup), Bluetooth via IntelBluetoothFirmware + BlueToolFixup + BTLEAdvFixup (all shipped in the EFI).
6. **Debug switches**: `-v` (verbose), `Target=67` (OC logs on the ESP), `ApplePanic`, and `debug=0x100` are all ON; turn them off for daily use.

> Note: the machine's internal/USB ESPs run a config with real identifiers (required for normal boot); the repo copy is the scrubbed placeholder version — identical in every other respect.

## Repository Layout

```
hackintosh-b460i-mac26/
├── README.md / README.en.md          # This file (ZH/EN)
├── AGENT_README.md                   # Onboarding guide for the handover USB's diagnostic agent
├── hardware/01-硬件清单.md            # Full hardware inventory
├── efi-backup/original-20260830/     # Read-only baseline of the macOS 13-era EFI (rollback)
├── efi-new/tahoe-oc107/EFI/          # ★ Live EFI source (= internal ESP = USB ESP; PlatformInfo placeholders, see above)
│   └── companion/HeliPort-v1.5.0.dmg # AX200 WiFi utility for the old itlwm setup (unused with ForbiddenItlwm)
├── docs/                             # 02-08: config exports/diff/upgrade assessment/EFI notes/install guide/handover manual
├── diagnostics/                      # Black-screen forensics archive
│   ├── findings.md                   # ★ Three diagnostic rounds (root cause/changes/verification)
│   ├── opencore/                     # OC logs from both ESPs (13 from USB / 7 from internal)
│   ├── nvram/                        # Full NVRAM export
│   ├── panic/                        # 54 DiagnosticReports + 4 decoded panic logs
│   └── sysdiagnose/                  # Sysdiagnose archive
├── deploy/                           # System-side patch: displaybrightness-refresh.sh + LaunchDaemon
├── scripts/                          # Config analysis/patch/build scripts (all reproducible)
└── tools/                            # OC 0.9.1/1.0.7/1.0.8, ProperTree (binaries not committed)
```

## Related Docs (Chinese)

- [docs/06-Tahoe全新EFI说明.md](docs/06-Tahoe全新EFI说明.md) — new EFI components/parameters/risks
- [docs/07-全新安装macOS26完整步骤.md](docs/07-全新安装macOS26完整步骤.md) — full install walkthrough
- [diagnostics/findings.md](diagnostics/findings.md) — three-round diagnostic record
- [docs/08-外部诊断Agent交接手册.md](docs/08-外部诊断Agent交接手册.md) — forensics conventions and decision tree

## Git Conventions

Every change is committed; diagnostics are committed round by round (`8aa74d2` forensics → `84d0394` EFI swap → `75cbcbe` ResizeAppleGpuBars) so any stage can be revisited. The PlatformInfo values (serial/MLB/UUID/ROM) in the committed configs are placeholders — generate your own with GenSMBIOS or similar before using them.

[![](https://img.shields.io/badge/powered_by-dsh-4D6BFE?style=flat-square&logo=deepseek&logoColor=white)](https://github.com/deepseek-ai/deepseek-harness)
