# 原生会话与存储冒烟验收

使用 Flutter 自带的 integration_test（仅 dev_dependency）。默认 unit/widget 检查不启动设备；按需在 Android 模拟器/专用 Android 设备或 iOS 模拟器上运行：

```bash
fvm dart tool/verify_template.dart --device emulator-5554 --keep
# iOS：把设备 ID 换为 flutter devices 列出的 Simulator UUID。
```

Android 需 adb 在 PATH 中，或设置 ANDROID_HOME / ANDROID_SDK_ROOT。Apple 真机仍需要产品签名与单独验收；本工具仅支持 iOS Simulator。

工具复制到临时目录，生成唯一应用 ID，改名并生成 task_notes，完成普通分析/测试后，使用 flutter drive --keep-app-running 分三次独立启动运行 integration_test/native_session_test.dart；每轮完成后通过 adb force-stop / simctl terminate 停止这个唯一 ID 的进程，并核对三次结果的 PID 均不同：

1. `seed`：真实 Hive + flutter_secure_storage，使用本地 Mock 登录；通过 UI 设定深色主题和中文并持久化。
2. `restore`：保留应用数据安装下一阶段测试包并启动新进程，确认会话和设置仍在，然后通过 UI 退出。
3. `signed-out`：再次启动，确认会话为空、回到登录页，主题与语言仍保留。

不要把命令改成多次 flutter test：Flutter 3.41 的集成测试结束会卸载应用，使下一阶段丢失数据。drive 的保留安装选项兼容项目 SDK。

日志只记录阶段与进程 PID，不输出 Token/密钥/会话记录。未指定合法阶段时测试在打开存储前失败；seed 遇到已有会话或引导完成状态也失败，不清空数据。

不要在真实产品的 Bundle ID 上手动运行 seed；使用工具生成的临时 App。模拟器/设备不会由这个工具自动清空或卸载，临时副本和唯一应用 ID 可从日志确认。模拟器磁盘与已安装测试 App 的清理按设备管理流程执行。

这证明对应模拟器/设备上的原生插件路径与进程重启行为。Mock API 没有验证服务器鉴权、远端撤销、真机硬件密钥库、锁屏/备份恢复、生产签名或商店分发。详细发布范围见 [发布清单](../RELEASE_CHECKLIST.md)。

真实后端按 [联调 recipe](real-backend-acceptance.md) 验收，本测试的 Mock 登录不代表后端通过。
