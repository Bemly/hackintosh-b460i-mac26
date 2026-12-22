# 13 · 2026-12-22 AMD ROCm/HIP 在 macOS 上有没有驱动？

**结论：没有可用驱动。ROCm/HIP 不能在当前这台 B460I 黑苹果（Intel x86_64 + RX 6800 16GB，gfx1030）的 macOS 26 上跑，OpenCore 也没有可加的东西。**

## 为什么不行

- ROCm 官方兼容矩阵写明 **"Applies to Linux and Windows"**，操作系统一栏只有 Linux 发行版和 Windows 11，**没有 macOS / Darwin**：<https://rocm.docs.amd.com/en/latest/compatibility/compatibility-matrix.html>
- ROCm 的底层依赖 Linux 内核的 `amdgpu` + `amdkfd`（`/dev/kfd`、HSA/ROCr）。XNU 没有这些接口，也不能加载 Linux 的 `.ko`。macOS 自带的 AMD 驱动只提供图形/Metal（本机 `system_profiler` 显示 `Metal Support: Metal 3`），不暴露 ROCm/HIP 运行时。
- 2026 下半年出现的 macOS AMD 计算项目**全部是 Apple Silicon + 雷电外接显卡**，不支持这台 Intel 黑苹果的内插 RX 6800（RDNA2）：

| 项目 | 做什么 | 为什么不适用 |
|---|---|---|
| lemonade-sdk/mac-amdgpu（v0.1.96） | PCIDriverKit 驱动 + HSA 运行时 | 仅 Apple Silicon + Thunderbolt 5 + R9700 (gfx1201) |
| lemonade-sdk/mac_linuxgpu | 把 Linux amdgpu+amdkfd 塞进 DriverKit | 仅 Apple Silicon + Thunderbolt |
| trozzelle/macrdna、cinder | 用户态 RDNA 驱动 + SDK | 仅 Apple Silicon + Thunderbolt，RDNA4 |
| tinygrad TinyGPU | macOS 13+ DriverKit eGPU 驱动（tinygrad） | 要 USB4/Thunderbolt eGPU，AMD 仅 RDNA3+，不支持 x86 内插卡 |
| cezarc1/chestnut-py | Mac 用 USB Chestnut 底座接桌面显卡 | M 系列 Mac + Chestnut，AMD 仅 RDNA3+ |
| CHIP-SPV/chipStar 1.4 | 实验性 Vulkan 后端把 HIP 编译到别的 GPU（非 ROCm） | 仅 Apple Silicon macOS + KosmicKrisp 路径；要定制 LLVM + Vulkan 1.3，非 Intel |
| cleett/amda | Rust 写的 CUDA 兼容 AMD 栈（非 ROCm） | 走 Linux `/dev/kfd`；macOS 只能 MockBackend，无真 GPU |

- 想真正用 ROCm/HIP：只能装 Linux（双系统或另一台机器）用 amdgpu 驱动；当前 macOS 上无解。macOS 里能用的是 Metal 路线：Metal 3 已经驱动 RX 6800，llama.cpp/Blender 等有 Metal 后端；PyTorch MPS 在 RDNA2 上还有已知的 `F.linear` 错误结果问题（<https://github.com/pytorch/pytorch/issues/178697>），不是 ROCm。
- 不要从网上找所谓 "macOS ROCm kext" 安装：没有这样的项目，内核层也接不上。

**本次未改动任何 EFI/config。**

> 后续可行性分析见 [docs/14](docs/14-2026-12-22-把Linux-amdgpu搬到macOS的可行性.md)。
