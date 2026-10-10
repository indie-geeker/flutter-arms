# 派生 App 发布清单

本文件是待执行清单，不代表模板或你的 App 已通过。

## 本地与 CI

- [ ] `.fvmrc` 固定 SDK 可安装，pub get 不改变该 SDK 的锁文件；stable 兼容性单独查看。
- [ ] fresh checkout 完成 slang/build_runner，format check、fatal-infos analyze、unit/widget tests 通过。
- [ ] `tool/verify_template.dart` 派生流程通过。
- [ ] 在实际交付提交上运行云端固定 SDK/stable 流水线并保存结果链接；本地命令和流水线源码检查不能代替云端执行。
- [ ] `tool/build_prod.sh --compile-only apk|web|macos|ios` 通过对应编译；普通 PR 无须业务秘密。
- [ ] 解包最终 APK，apkanalyzer/aapt 检查 INTERNET 和 backup XML；codesign 检查 macOS network.client 与 Keychain group。
- [ ] 验证错误配置被 validate_prod 和运行时拦截。API_BASE_URL 真实，USE_MOCK_API=false，无秘密写入 define。

## 签名与身份

- [ ] Android android/key.properties 指向真实 release keystore，含 storeFile、storePassword、keyAlias、keyPassword；storeFile 相对 android/ 或为绝对路径，文件已忽略。
- [ ] 用 `apksigner verify --verbose --print-certs <apk>` 核对签名证书指纹不是 Android Debug；AAB 用 jarsigner/keytool 检查并在 Play 上传密钥管理中核对。
- [ ] Apple 在 Xcode 选择真实 Team、Bundle ID、capability、provisioning，Archive/Export 生成所需 Store 或 Developer ID 产物；`codesign -dv --verbose=4 <app>` 中 ad-hoc/无 Team 只算编译验证。
- [ ] dev/prod 可以并存，名称/Bundle ID/Keychain group 互相隔离；已有 prod ID 未改变。

macOS 的 --compile-only 路径先生成 Flutter 配置，再使用 xcodebuild CODE_SIGNING_ALLOWED=NO。日常 dev 如启用 Keychain capability，仍需在 Xcode 配好自己的 Team/开发证书；不要通过删除 capability 或退回明文来绕过。

`tool/build_prod.sh` 不会自动分发；缺凭据不回退 debug signing。Apple 正式 archive/export 留在 Xcode 或具体产品的发布流水线中，脚本不会把 ad-hoc 构建称为正式签名完成。

## 设备与数据

可先用 [原生会话冒烟工具](recipes/native-session-smoke.md) 验证临时 App 的真实插件与进程恢复；下列产品级项目仍需单独执行。

- [ ] Android/iOS/macOS 真机或目标环境上：首次启动、锁屏后读写、冷启动恢复、旧版本升级、卸载/重装与备份恢复行为符合产品预期。
- [ ] 旧安全凭据迁移；旧明文密钥触发重新登录；缺密钥/损坏数据保留原文件且可诊断。不要用真实用户资料做破坏性实验。
- [ ] 登录 A→退出→登录 B，刷新/退出并发、离线恢复、远端撤销；服务器拒绝旧用户和越权操作。
- [ ] 360/390 手机、768/1440 宽屏、字体放大、键盘、弹窗和中文显示；真实触摸/屏幕阅读器按支持平台验收。
- [ ] Web HTTPS、安全响应头、浏览器存储清理/域迁移，确认没有把 WebCrypto 当作原生 Keychain 等价物。

## 后端与商店

开始联调前准备测试 API、接口契约、专用账号 A/B、凭据过期/撤销方式与 Web origin；设备迁移准备可安装旧版、可丢弃数据与必要开发签名。缺条件的项目记为未执行。

真实接口字段、刷新/退出语义和执行步骤见 [后端联调 recipe](recipes/real-backend-acceptance.md)。

- [ ] 真实接口契约、限流、数据权限、超时/取消、账号注销与隐私政策完成。
- [ ] 按产品接入的 Analytics/Crash/Push/IAP/Deep Link 完成 consent、服务端回执/来源校验与真实账户验收。
- [ ] 商店隐私表、权限理由、截图、订阅说明、签名与审核账号完成。

CI 编译 ≠ 真机验收 ≠ 真实签名 ≠ 后端联调 ≠ 商店通过。

每个验收项记录实际 SDK、提交、平台与 Passed / Failed / Not run；只验承诺支持的平台，不把 Mock、模拟器或无签名结果作为真实后端与商店证明。
