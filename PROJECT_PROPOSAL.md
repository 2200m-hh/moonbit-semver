# 一页项目说明：moonbit-semver

## 1. 真实需求

MoonBit 生态在分发工具链、包和示例时，需要一个可靠、无依赖、易审计的版本号解析与比较组件。直接照搬其他语言的 SemVer 库会带来额外依赖和语义偏差；本项目用 MoonBit 原生实现一个边界清晰的 SemVer 2.0.0 子集，作为可复用的基础组件。

## 2. 目标

在 11 月赛季内交付一个可运行、可测试、可维护的 MoonBit 库：

- 严格解析 `MAJOR.MINOR.PATCH[-PRERELEASE][+BUILD]`；
- 校验前导零、非法字符与空标识符；
- 按 SemVer 2.0.0 正确比较优先级，build metadata 不参与比较；
- 提供 README、API 说明、82 组测试（主库 75 + ci-gate 样例 7）与可传参 CLI demo。
- 提供可配置发版门禁与锁文件一致性校验：按策略逐条判定版本变更，并一次性报告锁文件与清单的所有不一致。
- 支持从 JSON 清单读取根需求与发布目录，先校验再求解，可用于 CI 门禁。
- 求解失败时输出最小冲突声明集，并可按包名排序渲染为可复现锁文件。
- 提供发布兼容性审计：变更分级、breaking 判定、版本清单报告与多约束交集筛选。
- 提供传递依赖版本求解：按需求与发布元数据选择版本，支持回溯与循环依赖。

## 3. 非目标

- 不实现完整的包管理器语义（依赖解析、自动升级与网络分发）。
- 不实现包管理、网络分发或自动升级逻辑。
- 不引入第三方依赖。

## 4. 交付物

| 交付物 | 位置 |
| --- | --- |
| 核心库 | `src/version.mbt` |
| 扩展模块 | `src/range.mbt`、`src/bump.mbt`、`src/inspect.mbt`、`src/format.mbt` |
| 工具链模块 | `src/audit.mbt`、`src/resolve.mbt`、`src/manifest.mbt`、`src/policy.mbt`、`src/verify.mbt` |
| 测试 | `src/version_test.mbt`、`src/spec_test.mbt`、`src/extensions_test.mbt` |
| 工具链测试 | `src/audit_test.mbt`、`src/resolve_test.mbt`、`src/manifest_test.mbt`、`src/policy_test.mbt`、`src/verify_test.mbt` |
| 可传参 CLI | `src/cmd/main.mbt` |
| 求解器 / 门禁 CLI | `src/cmd_resolve/main.mbt`、`src/cmd_gate/main.mbt` |
| CI 工作流 | `.github/workflows/ci.yml` |
| 开发日志 | `DEVELOPMENT_LOG.md` |
| 项目说明 | `README.md` |
| AI 使用说明 | `AI_USAGE.md` |
| 许可证 | `LICENSE` |
| 变更记录 | `CHANGELOG.md` |

## 5. 验证方式

```bash
moon check
moon test --target js
moon run src/cmd --target js -- 1.0.0-beta.2 1.0.0-beta.11
```

当前结果：类型检查 0 错误，测试 82/82 通过（含下游 ci-gate 样例 7 组），CLI、门禁与 ci-gate 样例输出符合 SemVer 规则。

## 6. 技术要点

- 用字符遍历和 `unsafe_substring` 自行实现切分，避免任何外部依赖。
- 预发布优先级按规范分三种情况：数字 vs 数字按整数比较；数字 vs 非数字时数字更低；非数字 vs 非数字按字典序比较。
- 较短的预发布标识符序列在前缀相同时优先级更低。
- 构建元数据保留在 `Version.build` 中，但 `compare` 完全忽略它。

## 7. AI 使用说明

AI 参与了代码生成、接口设计、测试用例编写和文档撰写。参赛者需要在提交前逐项复核：解析规则是否符合 SemVer 2.0.0、边界条件是否覆盖、错误信息是否可读、许可证是否合规。详细记录见 `AI_USAGE.md`。

## 8. 时间表

| 阶段 | 时间 | 内容 |
| --- | --- | --- |
| 选题与规则调研 | 第 1 天 | 确认赛事要求、SemVer 规范边界 |
| 实现与测试 | 第 2 天 | 完成解析、比较、测试与 demo |
| 文档与开源合规 | 第 3 天 | README、AI 说明、许可证、提交记录 |
| 报名与提交 | 第 4 天 | 推送公开仓库、填写飞书报名表、入群 |
