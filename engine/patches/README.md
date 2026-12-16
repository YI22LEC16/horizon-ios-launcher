# LEC启动器自己的上游补丁集

上游：horizon-rust/horizon，固定 9be63b552abe16ce947a5dfca1288573d934bd72。
CI 克隆上游后用 `git apply` 依次打这些补丁。我们自己写的，只改
平台条件，不搬任何其他启动器的补丁。

- 0001-arboard-ios：剪贴板库 arboard 的条件是「不是 Android 就带」，
  iOS 被误伤带进 Linux wayland 编不过。iOS 先走内存剪贴板，
  后接 UIPasteboard（我们自己写）。
- 0002-wgpu-metal-ios：wgpu 的 gles 功能条件是「不是 macOS 就带」，
  iOS 没有 GLES。iOS 只走 Metal。
- 0003-winit-wgpu-ios-cfg：探针第二层。winit 的键盘补充/扫描码
  扩展 iOS 没有（上游只给 Android 做了空实现，iOS 同样处理）；
  HDR 的 Vulkan 代码条件是「不是 macOS」，iOS 走 Metal，
  按 macOS 同样跳过（含调用方两处）。
- 0004-resources-dir-env：iOS 资源在 App 沙盒里，引擎默认找
  `.local/horizon-client/26.3` 对不上。入口用 LEC_RESOURCES_DIR
  告诉引擎确切位置，桌面默认不变。
