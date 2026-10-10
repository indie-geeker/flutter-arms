# 安全边界与恢复

## 凭据与持久化

Hive 的完整 session record 包含 access/refresh token 和 user，使用一个 key 写入 encrypted box。Hive cipher key 只保存到平台 secure storage。Android 显式 `resetOnError:false`，避免插件在解密错误时删除唯一密钥；启用插件的迁移备份保护。读取/验证密钥失败即停止启动，**没有明文 fallback**。

迁移只处理模板拥有的 key。旧安全密钥可解密的完整 token/user 迁入 record；只有 token 或损坏 user 不会恢复登录。旧明文 key box 迁入 secure storage 后强制重新登录，验证成功才删除旧 cipher key；无关业务条目不清理。退出写入持久的 signed-out 标记，避免下次启动从遗留字段恢复已退出身份。

密钥丢失、冲突或错误时，不生成替代密钥覆盖已有 encrypted box，且 `crashRecovery:false` 阻止 Hive 将解密失败当作可截断尾部。恢复页不展示原始异常/堆栈。重试不会自动删除文件；长期故障应先备份本地资料、确认 Keychain/系统访问与签名身份，不用“卸载重装”充当默认修复。

Android backup XML 排除安全存储偏好与 Hive key/secure box，普通业务 box 仍可备份。Apple entitlements 使用当前 AppIdentifierPrefix + Bundle ID 的 Keychain group；dev/prod 身份分离。必须在真实签名设备上验收读写、冷启动、升级和恢复。Web secure storage 依赖 HTTPS/localhost 与浏览器 WebCrypto，不能等同原生硬件安全边界，且 XSS 能访问应用运行时数据。

## 网络与环境

生产环境拒绝无效/带凭据、query、fragment 的 API URL、非 HTTPS、占位后端、localhost 和 Mock；入口与 native flavor 不一致也失败。开发 Mock 使用合成账号 admin/admin，只覆盖演示端点。生产认证/权限必须由服务器判断，客户端路由 guard 不构成服务端授权。

网络层只有一次认证重试；用户切换使旧响应取消。模板未实现 OAuth、Deep Link、Push/IAP 回调校验，不能将这些能力视为已具备。接入时按具体提供方处理 state/nonce、来源和业务权限。

## 日志

HTTP 只记录方法、status 和耗时，不记录 URL（路径/query 也可能敏感）、headers、body。ProviderObserver 不 dump 任何值。未捕获异常仅记录事件名、类型与栈，生产 error/warning 不随 verbose 关闭。

AppLog 的 String message 必须由调用方提供固定事件或安全元数据；它不是可接受任意秘密字符串的通用脱敏器。不要 `logger.error(error.toString())` 或 dump Result/Failure。异常对象不 stringify；合成 token/密码与嵌套 cause 测试覆盖现有入口。默认仅本地 Talker，无 Crash SDK 或远端上传保证。

## 发布

`--dart-define` 是公开客户端配置，不能保存服务端密钥。Android 不再用 debug keystore 伪装 Release；缺签名时仅编译验证。Apple ad-hoc/unsigned 也不能视为商店产物。遵循 [发布清单](../RELEASE_CHECKLIST.md)，检查实际产物和签名身份。

当前 `pubspec.lock` 锁定 flutter_secure_storage 10.3.2。早期配置核查使用 10.3.1 源码；该记录不能作为 10.3.2 的设备迁移验收。变更插件版本时核对默认选项和迁移行为，并使用旧版本数据在目标设备验证；实际依赖以 lockfile 为准。
