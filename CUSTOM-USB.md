# Mac → Android USB 扩展屏定制版

这是基于 [peetzweg/opendisplay v1.37.1](https://github.com/peetzweg/opendisplay/tree/v1.37.1) 的个人 fork。目标是让 Apple Silicon Mac 通过一根 USB 线把 Android 平板用作扩展屏。**USB 配件模式、扩展桌面、硬件 HEVC、H.264 回退、触控、布局记忆和最后一帧补发均来自上游**；下表列的是这个 fork 改了什么。

| 场景 | 上游 v1.37.1 | 本定制版 |
|---|---|---|
| 平板上的文字大小 | 四档桌面大小 | 保留四档，另加 50%、60%、70%。在 3200×2136 的小米平板 7 Pro 上对应 800×534、960×640、1120×748 点，均为 2× 输出。无固定摆放坐标。 |
| Mac 启动与连接 | 同时寻找网络、Apple USB 和 Android USB 接收端 | 只启动 Android 配件发现；不启动 Bonjour 浏览、Apple USB 监听或手动网络连接入口。无需 ADB、热点或 USB 网络共享。 |
| Mac 光标 | 位置约每 8 ms 检查，形状约每 33 ms 检查 | 接缝和正常移动仍是 **8 ms**；离平板超过 160 点并连续静止 32 次后改为 **24 ms**。进入平板立即调度形状检查，离开即停；重连时清理旧定时器。 |
| Mac 构建与日志 | 官方应用身份及更新流程；保留诊断日志 | 本地脚本以 Swift `-O` 构建 arm64 应用，使用独立于官方发行版的本地身份，不接入官方更新；关闭发送端文件和控制台日志，不再格式化 PHONE-STATS，保留用户可见的错误提示。 |
| Android 连接 | 网络服务广告、TCP 接听及 UDP 光标通道可用 | **USB Lab** 仅使用 USB 配件会话，不启动三项网络服务；保留 USB 光标、触控和保活。原版在 USB 下本来也不持有 Wi-Fi 高性能锁。 |
| Android 解码 | 输出队列空等 10 ms；拆分、复制并重新拼接压缩片段 | USB Lab 默认等待 **50 ms**，有数据即提前返回，可在设置切回 10 ms。压缩片段直接从入站数组写入硬解缓冲，只单独保存需要长期持有的参数集；队列较短时跳过积压扫描。 |
| Android 统计及设置 | 滚动统计、向发送端上报、应用日志、摇动打开设置 | 关闭应用日志和周期统计上报；浮层隐藏时保留基础 FPS 和字节计数，跳过逐帧延迟解析与采样。关闭摇动传感器，连接时用系统返回打开设置。 |

## 安装

从 [Releases](https://github.com/GuJin/opendisplay/releases) 下载 Mac arm64 ZIP 和 Android APK。Mac 解压后运行 **OpenDisplay Local.app**，按需授予屏幕录制权限；要从平板控制 Mac，还需要辅助功能权限。Mac 包为本地 ad hoc 签名，未做 Apple 公证。不要同时运行两个本地发送端版本。

平板安装 **OpenDisplay USB Lab**，包名为 `com.peetzweg.opendisplay.usblab`，可以与官方接收端并存。用支持数据的 USB 线连接，按系统提示选择 USB Lab 并允许使用配件；试用时可只选本次。Android 包由本地 debug 密钥签名，今后覆盖安装须沿用同一签名。签名材料不在仓库里。新的接收端安装 ID 可能被 Mac 当作新设备，第一次使用请核对桌面大小和显示器排列。

## 实测范围

- Apple Silicon Mac + 小米平板 7 Pro：扩展屏 960×640 点、1920×1280 像素，HEVC、Best、目标 60 fps。受控滚动测试中，单开 Swift 优化后，Mac 进程 CPU 平均从 7.85% 降到 5.84%（单核为 100%）。
- 平板独立硬解测试：10 → 50 ms 后，HEVC 空等待返回约 92 → 20 次/秒，测试进程 CPU 平均 5.15% → 1.21%。不是整机耗电测试。
- 两端定制版的完整 USB 会话中，三轮滚动实际呈现约 **37、59、33 fps**；尚不能宣称稳定 60 fps。这些数据采自第二轮优化期间，不是对最终 8/24 ms 包重新跑过的帧率基准。最终包已验证 USB 重连与布局。物理拔插、休眠唤醒和主观跨屏手感未完成系统验收。

## 构建、维护与回滚

新版 Mac 发送端会通过 USB 把显示器息屏和唤醒事件通知 USB Lab。正常连接时保持平板亮屏；Mac 显示器息屏时遮黑画面并释放常亮标志，残留视频帧不会恢复常亮。实际灭屏由 Android 系统控制，需关闭开发者选项的“充电时保持唤醒”。如果平板已经自动锁屏，仍可能需要手动解锁才能重连。构建 Mac 时，若官方 app 不在默认目录，可用 `OPENDISPLAY_RESOURCE_APP` 指定已有 1.37.1 应用作为资源来源。

- 唯一定制维护分支：`usb-custom`；上游参照标签：`v1.37.1`；最早已验证的定制基准：`local-baseline-v1.37.1`。查看完整源码差异：`git diff v1.37.1..usb-custom`。
- Mac：安装上游 **1.37.1** 到 `/Applications/OpenDisplay.app` 以提供图标资源；使用 Apple Command Line Tools，执行 `bash tools/build-local-sender.sh "$PWD/OpenDisplay Local.app"`，目标路径须不存在。运行已打好的 ZIP 不需要从源码编译。
- Android：在 `Android/` 下使用 JDK 17 和 Android SDK 36 执行 `bash gradlew :app:testUsbLabUnitTest :app:assembleUsbLab -PappVersionName=1.37.1-usb2`。产物位于 `app/build/outputs/apk/usbLab/`。
- 源码回滚可用 `git worktree add --detach ../OpenDisplay-baseline local-baseline-v1.37.1`。要回退实际使用的应用，退出当前发送端，再启动保留的旧 Mac 包；平板可在重新插线时选择官方接收端。Git 标签不包含设备偏好、系统权限或显示器排列。
