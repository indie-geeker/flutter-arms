---
name: flutter-arms-feature
description: 为本 Flutter 项目新增完整业务模块，串接 API、状态、路由与翻译。适用于需要模块脚手架或跨层接入的任务；普通样式、单个组件和局部测试修改无需调用。
---

# 新增业务模块

先参考相近 Feature，确认目标是简单本地页面还是需要 Repository 的完整数据流程。按实际职责选择文件，不给简单页面补空层。

需要完整 REST 列表模块时使用仓库根目录的命令：

```bash
fvm dart tool/gen_feature.dart --name task_notes --guard auth
bash tool/gen.sh
```

生成器会创建 8 个业务文件和 2 个测试，并注册路由与中英标题；公开页面使用 `--guard public`。它仅支持模板 Router 结构，冲突时先检查目标内容，不覆盖已有模块。具体契约见 [新增 Feature](../../../docs/ai/TEMPLATE_GUIDE.md#新增-feature)。

结合真实接口补齐 DTO、实体映射、Repository、状态和页面；明确加载、空、错误、重试与成功行为。页面入口仍需连接到产品导航。无需后端的页面可直接实现，不调用生成器。

- 涉及跨层依赖或协调时，查阅 [架构](../../../docs/ai/ARCHITECTURE.md)。
- 涉及认证、持久化或敏感日志时，查阅 [安全边界](../../../docs/ai/SECURITY.md)，沿用 AuthSession 的会话所有权。
- 选择测试替身和验证范围时，查阅 [测试投入](../../../docs/ai/TEMPLATE_GUIDE.md#测试投入)，优先验证实际映射、失败恢复和生命周期行为。

修改生成输入后重新生成；运行涉及模块的测试与分析。仅当改动脚手架或派生工具时执行临时副本验收，不将普通功能开发扩展为模板重构。
