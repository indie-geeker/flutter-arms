# 实际架构与边界

以当前源代码为准。目标是一个人维护多个 App，不要求固定层数。

## 数据流

`Page → Notifier/ViewModel → application 中的 Repository Provider → Repository → Retrofit API → Dio`。

已有 Auth/Feedback 保留有用的 RemoteDataSource 测试边界；新生成的基本列表直接由 Data Repository 调用 Retrofit API。默认没有 ApiClient 第二条路径，也没有纯转发 UseCase。

- Domain：实体、Repository 合同、Result/Failure；不引入 Dio/Hive/Retrofit。
- Data：DTO、供应商/API 适配、异常转换。`.asApi()` 在直接调用 Retrofit 的边界解封 AppException；已有 adapter 已转换时 Repository 不重复调用。
- Application：Provider 组合与跨调用协调；会话所有权在 AuthSession。
- Presentation：读取 Repository 合同与领域状态，显示 i18n Failure；不导入 Data 实现。
- Core 不导入 Features。跨 Feature 依赖只在具体 import 前标注理由；常见入口放 app/router，而不是业务之间互相访问。

`test/core/architecture_test.dart` 使用文本 import 扫描，不是 AST 分析，也不能证明没有所有形式的循环依赖。不以 fast-track 注释绕过 Data 边界。

## 会话一致性

`AuthSession` 是唯一会话写入者；`AuthSessionState` 只包含 user、revision、error，不含密码或 token。UI 的 auth/currentUser Provider 是投影。

登录先创建 revision，清理旧会话，使用候选 token 请求 `/auth/me`，最后将 token+user 写为一个 encrypted Hive record，再发布已登录状态。任何阶段失败均不发布半套身份。A→B、logout、迟到请求依 revision 失效。磁盘写操作串行，网络请求不占写队列。

`TokenInterceptor` 通过 Core 的 AuthTokenRefresher 端口访问会话；bootstrap 注入 Auth 实现，Core 不知道具体 Feature。刷新按 revision single-flight；临时错误保留会话，终止性认证错误失效；每个请求最多重试一次。旧用户的迟到 200/401 不能进入新会话。退出使用动作开始时捕获的 token 撤销远端，内存立即失效；本地失败由可重试提示展示。

页面销毁后不会写已释放 Ref。已发起登录可以继续由会话 owner 完成；logout 或下一次登录会使旧操作失效。没有全局 BaseViewModel 或通用事务框架。

## 生命周期与基础设施

`bootstrap` 创建一份 binding/错误处理器并立即挂载 StartupGate。存储初始化共享 in-flight Future，失败保留数据并可重试。KvStorage 通过 ProviderScope 注入，HiveKvStorage 是实例而不是静态单例；initializer 负责关闭自己打开的 boxes。Dio Provider 在容器释放时 close，App 负责 Router、AuthListenable 和 SuperOverlayIntegration。

App 使用 `WidgetsFlutterBinding`、Flutter 原生逻辑像素和局部内容限宽。SuperOverlayIntegration 连接 MaterialApp.router；`AppDialog` 封装 `SuperOverlay.dialog`、`SuperOverlay.popup` 的有用所有权约定。未引入第二套 overlay。

`AppDialog.showLoading` 返回所属 handle；调用方在 finally 中关闭该 handle，不按全局当前 Loading 关闭。Overlay 0.4 的内容 builder 直接接收自己的 typed handle。确认框使用可滚动内容与可换行 actions，保留系统文字缩放。

`example/` 是独立运行的依赖库演示应用，不参与业务分层或主应用启动。它独立锁定 updater、屏幕适配和 overlay；避免 updater 3.2 的 package_info_plus 8 / win32 5 约束使主应用的日志或 Windows 安全存储降级。主应用保持单 package、原生逻辑像素；固定稿缩放由示例显式开启。

主应用的 analyzer 与 build_runner 排除 `example/**`；示例由独立 CI 检查。避免代码生成器遍历其临时插件源码与另一份依赖图。

## 扩展规则

新增简单页面可以只有 Page+Notifier。需要后端替换或 DTO 转换时使用 Repository。协调多个 Repository、有可复用业务决策时才提取 UseCase；不为 SOLID 数量指标建空层。

后端替换落在 Data 和 application Provider。Theme、Locale、业务 Entity/页面尽量不变。100 页时按 Feature 维护路由列表，再在 AppRouter 汇总；不提前引入路由注册框架。详细新增流程见 TEMPLATE_GUIDE.md。
