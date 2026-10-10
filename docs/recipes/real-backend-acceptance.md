# 真实后端联调：当前契约与验收步骤

状态：待测试环境。本文从当前 Dart 实现提取契约，不代表服务器已经实现或通过联调。无需先接入 Firebase/Supabase；先让选定后端满足这个 App 的实际需求。

## 开始前只需要这些信息

- 可从目标设备访问的测试 HTTPS API base URL，以及 Web 测试站点 origin。
- 接口文档或脱敏请求/响应样例；确认 base URL 是否已经含 `/api` 等前缀。
- 专用测试账号 A/B；账号凭据通过现有安全渠道提供，在 App 登录页输入，不放进 dart-define、仓库或验收报告。
- 使 access token 过期、撤销 refresh token、延迟请求的测试方式。优先使用后端测试环境已有能力，不为模板预建管理后台。
- 明确退出的撤销范围：当前设备/session 还是全部设备，以及离线退出时旧凭据的有效期策略。

## 当前客户端要求的最小 REST 契约

以下相对路径来自 `lib/features/auth/data/datasources/retrofit_auth_remote_datasource.dart` 的 RetrofitAuthApi。JSON 字段名来自 token_model.dart / user_model.dart；当前没有统一 `data` envelope 的解包层。

| 方法 / 路径 | 请求 | 成功响应 | 当前客户端行为 |
|---|---|---|---|
| POST /auth/login | JSON `{"username":"<test-user>","password":"<input>"}`；不附加旧 Bearer | JSON `{"accessToken":"<non-empty>","refreshToken":"<non-empty>"}` | 用候选 access token 请求 /me；两步成功后才提交完整会话 |
| GET /auth/me | `Authorization: Bearer <candidate-access-token>` | JSON `{"id":"<string>","name":"<string>","email":"<string>"}` | 三个字段为必填字符串，不接受数字 id 或 null email；此请求不参与自动刷新 |
| POST /auth/refresh | JSON `{"refreshToken":"<current-refresh-token>"}`；无自动 Bearer | JSON `{"accessToken":"<non-empty>","refreshToken":"<string>"}` | refreshToken 必须存在；空串表示保留旧值，非空表示轮换。缺字段/返回 null 不能替代空串 |
| POST /auth/logout | 捕获的旧 access token 作为 Bearer；当前没有 body | 成功 2xx，建议 204 | 先在本地失效，再尽力远端撤销；远端失败不恢复本地会话，也没有持久重试队列 |

返回 HTTP 401 会映射为 AuthException；刷新返回 401 会清理当前会话。400/403/5xx 和网络错误不等同于 refresh 被拒绝，当前刷新器保留本地会话并返回 unavailable。若后端用 400 表示 refresh 失效，应先在 Auth 数据源适配确定的服务端错误码，不把所有 400 全局当成登出。

受保护的业务请求使用 dioProvider：401 触发按会话合并刷新，每个原请求最多重试一次；重试仍 401 会清理会话。认证端点使用 requiresAuth:false，/me 与 /logout 自己传 Bearer。测试刷新时应使用受保护业务接口，例如保留 Feedback 模块时的 GET /feedback，不能拿 /auth/me 来触发自动刷新。

启动恢复读取本地完整会话，不会在每次启动先调用 /me；服务器撤销状态会在后续受保护请求时发现。离线启动能看到本地登录态，不证明服务器仍认可该凭据。

证据入口：AuthRepositoryImpl.login/logout、AuthRemoteTokenRefresher.refresh、TokenInterceptor.onError、AuthSession.build、AppExceptionMapper.fromDio。

## 在专用派生 App 中运行

先按照模板改名流程生成独立 Bundle ID；不要对已发布 App 或真实用户数据做联调实验。把测试环境的非秘密配置写入派生 App 的 env/dev.json：

```json
{
  "APP_NAME": "Backend Acceptance",
  "API_BASE_URL": "<测试环境的真实 HTTPS base URL>",
  "ENABLE_LOG": "false",
  "USE_MOCK_API": "false"
}
```

随后执行 `tool/run_dev.sh -d <device-id>`。env/dev.json 已被忽略，但仍不能用于保存密码、服务端 secret 或私钥。由服务器请求记录确认请求确实到达测试环境；单看客户端登录成功无法排除误用 Mock。

Web 使用实际 HTTPS origin，服务端验证 OPTIONS、Authorization/Content-Type 及所用方法的 CORS 规则；GET /feedback 等返回类型仍以对应 DTO 为准。本机 HTTP fixture 的既有结果不能替代真实域名与 CORS 验收。

## 高 ROI 验收顺序

| 顺序 | 操作与观察 | 通过标准 |
|---|---|---|
| 1 正常登录 | A 登录，检查 login 与候选 Bearer 的 /me，关闭进程再打开 | 本地完整会话一致；后端识别为 A |
| 2 部分失败 | login 成功而 /me 失败；再模拟无效响应字段 | 不出现半登录态；可再次登录 |
| 3 刷新与轮换 | 让 access 过期，触发多个同会话受保护请求 | 同批请求合并刷新；每个请求最多重试一次；轮换后的凭据可在重启后使用 |
| 4 无效刷新 | 撤销 refresh，再触发 401；另测超时/断网 | 明确拒绝清理会话；临时失败保留会话并允许用户重试 |
| 5 账号边界 | 延迟 A 的请求/刷新，退出并登录 B，再释放 A 响应 | UI/本地记录不回到 A，服务器拒绝越权访问 |
| 6 远端退出 | 在线退出后，用测试环境验证旧 access/refresh 的撤销范围；另测离线退出 | 本地始终失效；远端结果符合约定，不能以客户端登录页作为撤销证明 |
| 7 Web | HTTPS 页面登录、受保护请求、刷新页面、退出 | TLS/CORS 正常；按 Web 存储能力记录差异 |

只记录环境、客户端提交/源码快照、平台/SDK、用例、状态码、次数、预期和实际结果。不要保存 Authorization、密码、完整响应或会话 dump。

如果服务端退出必须携带 refreshToken/sessionId，修改 AuthRemoteDataSource、RetrofitAuthApi 和退出回归测试；如果只是字段命名或 envelope 不同，在 Auth 数据源/DTO 边界适配。没有第二个后端实现时，不新增通用 BackendProvider、服务定位器或多套 repository。

## 完成记录

每个用例按 Passed / Failed / Not run 记录；未提供测试环境时统一为 Not run。全部完成后才能标记该产品的后端联调通过；物理设备、正式签名、备份迁移和云端 CI 仍在 RELEASE_CHECKLIST.md 中单列。
