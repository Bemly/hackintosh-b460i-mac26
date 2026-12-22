# 14 · 2026-12-22 把 Linux amdgpu/amdkfd 搬到 macOS（gfx1030 / RX 6800）的可行性

## 一句话

**「把 Linux 驱动拿来直接编译/并行跑」不是只差编译一下：有人已经从工程上证明了思路可行（mac_linuxgpu，Apple Silicon），但那套东西需要一整个 Linux 内核 API 中间层（linuxu，约 15.6 万行）、17k 行 DriverKit 胶水、35k 行 HSA 运行时，且当前只支持 Apple Silicon + Thunderbolt 5 + R9700（gfx1201）。要落在本机 Intel x86_64 + 内插 RX 6800（gfx1030）上，没有现成代码，属于低可行性 / 大工程。**

## 已有先例：mac_linuxgpu 怎么做的

- <https://github.com/lemonade-sdk/mac_linuxgpu>：把 Linux `amdgpu` + `amdkfd` 的 **468 个文件原封不动**（一个声明的 3 行 patch + 2 个编译期干预）通过一个叫 `linuxu` 的层编进 **PCIDriverKit** 系统扩展。`linuxu` 实现 Linux 的 locking、workqueue、timer、RCU、DMA fence、内存管理、notifier、sysfs、firmware loader，并在 DriverKit 上接 PCI/DMA/MMIO/中断。`linuxu` 15.6 万行、dext 1.7 万行、HSA 3.5 万行（本地 clone 的 wc 实测）。
- 但它的 **平台标识就是 Apple Silicon**：xcodeproj `ARCHS = arm64; EXCLUDED_ARCHS[sdk=driverkit*] = x86_64;`，README 要求 *An Apple Silicon Mac and an AMD GPU in a Thunderbolt enclosure*，**只测过 R9700（gfx1201）**，alpha，compute only（没有显示栈），需要 Apple 开发者团队的 DriverKit PCI 与 system-extension entitlement，SIP disabled。
- 同门 <https://github.com/lemonade-sdk/mac-amdgpu>（0.1.96）也是 PCIDriverKit + HSA，明确 **Apple Silicon + Thunderbolt 5 + R9700**，其他卡 unverified。它的最大难点正是上面 `linuxu` 那一套，不是抄一份驱动源文件。
- 其他 2026 项目（macrdna/cinder/TinyGPU/chestnut-py）同样都是 Apple Silicon + 雷电外接；与 x86 内插卡无关。

## 为什么不是「复制 Linux 驱动」就能跑

1. Linux `amdgpu` 不是独立文件：它依赖 Linux 内核的 DRM core、KMS、TTM VRAM 管理器、GPU scheduler、dma-fence、workqueue/RCU、devres、sysfs、firmware loader。XNU 里没有这些 API，DriverKit 也不是 Linux 内核模块环境；要么写兼容层（mac_linuxgpu 的 linuxu），要么重写。直接 `kextc` 包一个 .ko 不行（XNU 加载不了 ELF/Linux 模块）。
2. **架构**：mac_linuxgpu 的编译目标只有 arm64，显式排除 x86_64；里面的内存序、barrier、cache 操作也是按 arm64 写的，要移植到 Intel x86_64。理论可改（DriverKit 在 Intel Mac 上存在），但没现成产物也没人测。
3. **设备接管**：在 Intel 黑苹果上，RX 6800 上电就被 Apple 的 `AMDRadeonX6000`（Metal 3）绑定，显示器也靠它。DriverKit 驱动要用 `IOPCIPrimaryMatch` 抢同一个 PCI 功能，就必须先让 Apple 的 AMD 驱动不加载（显示切到 UHD630），这会动现在的整套显示/加速配置。
4. **gfx1030 特有**：Linux amdgpu 对 gfx1030（RDNA2）的驱动支持是成熟的，所以源码头在；但 mac_linuxgpu 只在 R9700（gfx1201）上验证，README 说「other AMD GPUs supported by upstream amdgpu should match and probe, but are untested」。要自己调 firmware、SMU、GDDR6 training、PCIe BAR、DART/IOMMU 等，不是拿来就过。
5. **权限**：DriverKit PCI transport 的 entitlement 要 Apple 审批具体 match scope；mac_amdgpu README 还要求 SIP disabled，且写「不要 kill driver process，否则 IOPCIFamily panic」。黑苹果上这条路更窄。

## 结论

- 只是「让 Linux 驱动并在 macOS 上一起跑」：**不可行，不是复制/编译级别的事**。真正做过的是把 Linux 驱动源码 + 十几万行 OS 兼容层编成 DriverKit 扩展（Apple Silicon 的 R9700 上已有 alpha 先例）。
- 要在 **本机 Intel x86_64 + PCIe RX 6800 gfx1030**：**目前没有现成驱动，可行性低**；若当个人研究项目，需 arm64→x86_64 移植、gfx1030 bring-up、和 Apple AMDRadeon 抢设备的显示方案，周期按月/年算，不建议为日常用。
- 现实替代：macOS 内走 Metal 3（llama.cpp 等）；要 ROCm/HIP 就双系统 Linux。**本次未改动 EFI/config。**

## 追加：能不能让 Metal 3 暴露「原始 gfx1030 RDNA2」给 ROCm/HIP？

**不能。** Metal 3 是 Apple 的封闭图形/计算 API，不是 gfx1030 的裸机接口：Metal Shading Language 由 Apple 的编译器/Metal 驱动在内部编译到 GPU 指令，公开 API 没有提交 gfx1030 原生 ISA/ELF compute object 的入口，也没有 HSA/KFD、GPU 虚拟地址共享、queue 语义（这些是 ROCm/HIP 运行时的基础）。所以 Metal 不能变成 ROCm 的底层，也「暴露」不出 gfx1030。

**能做的是另一件事：HIP-on-Metal 源级翻译层（不是 ROCm）**：
- 2026-07 的 OpenFPM PR #18（mosaic-group/openfpm，still open）把 CUDA/HIP 源码经 Clang/HIP → SPIR-V → Vulkan → MoltenVK → Metal 在 M3 Pro 上跑通 SPH 模拟（约 10× CPU）。它是 source-level 的转换，不是 ROCm 二进制兼容，也只在 Apple Silicon 验证。
- chipStar 1.4（2026-12-15）的 experimental Vulkan backend 支持 Apple Silicon macOS（M4 + KosmicKrisp），要 custom LLVM + Vulkan 1.3，未测 Intel + RX 6800；其他 `mac_linuxgpu`/mac-amdgpu 是真正的内核驱动路线，和 Metal 无关。
- 这类路线最多支持 HIP 源程序的一个子集（warp intrinsics、动态并行、原子、fp64、性能语义都会打折），拿不到 `libamdhip64`、rocBLAS 等整个 ROCm 兼容层。可行度：跑几个小 HIP kernel 的研究原型「中低」，当完整 ROCm/HIP 用「不行」。

**结论不变：Metal 3 只能按 Metal 的模型用（MSL/MPS/llama.cpp 的 Metal 后端）；想 HIP 源码跑在 Metal 上只能走实验性 translation layer，既不是 ROCm，也不会给你「原始 gfx1030」的权限。**
