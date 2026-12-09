# 项目说明：moonbit-semver

> 工作稿：项目定位与技术说明，不是可直接提交的申报正文。若报名表要求「不要使用 AI 编写」，请本人改写后再提交。

## 1. 一句话

在 MoonBit 里做**版本约束代数与依赖冲突解释**：不只判断「一个版本是否满足一个范围」，而是回答「两个范围有没有交集、为什么冲突、谁包含谁」。

## 2. 真实需求

依赖图里通常同时存在多条版本约束。开发者真正需要的是：

- `^1.2.3` 与 `>=1.5.0` 是否相容？
- `^1.2.3` 与 `^2.0.0` 为什么冲突？
- `^1.2.3` 是否被 `>=1.0.0` 包含？
- 冲突报告能否直接指出不相容的两段区间，而不是只说「求解失败」？

单版本 `satisfies` 回答不了这些问题；约束代数可以。

## 3. 与 `moonsver` 的边界

`moonsver` 已经覆盖标准 SemVer 解析、任意精度、npm/Cargo/Ruby/strict 四种 range 语法、bump 与 JSON。本项目**不重复**这些：

- 保留自己的 SemVer 核心作为基础设施；
- 不实现第二套四种 range 语法；
- 新增 `moonsver` 没有的 range 代数、冲突解释、resolver/audit 组合。

| 能力 | `moonsver`（2026-12-06 README/API） | 本项目 |
|---|---|---|
| 解析、优先级、四种 range 语法、`satisfies`/min/max | 有 | 有（不宣称原创） |
| `intersect` / `overlaps` / `subset` / `equivalent` / `explain` | README 未列出 | **新增** |
| 最小冲突集 + `range algebra:` 诊断 | 无 | **新增** |
| 发版审计、门禁策略、锁文件校验 | 无 | **新增** |

## 4. 本期新增

| 模块 | 内容 |
|---|---|
| `src/algebra.mbt` | comparator group 归一化为区间；`intersect` / `overlaps` / `subset` / `equivalent` / `is_empty_range` / `explain` |
| `src/cmd_algebra/` | `intersect` / `overlaps` / `subset` / `explain` 四条 CLI；空/假退出 1，参数错误退出 2 |
| `src/resolve.mbt` | `resolve_detailed` 的最小冲突集后追加 `range algebra:`，指出哪两条声明不相容 |
| `src/algebra_test.mbt` | 12 组代数测试：交集、开闭边界、通配符、exact pin、disjoint、subset、equivalent、explain、无界包含 |

本期新增约 **325 有效行**；旧版 SemVer 核心、resolver、audit、policy、verify 代码不计入本期新增。

## 5. 验证

```bash
moon check --deny-warn
moon test --target js --deny-warn
moon run src/cmd_algebra --target js -- intersect "^1.2.3" ">=1.5.0"
moon run src/cmd_algebra --target js -- overlaps "^1.2.3" "^2.0.0"
moon run src/cmd_resolve --target js -- conflict
```

当前结果：

- **97/97 测试通过**；
- 有效非测试源码 **2,759 行**（原始 3,296 行）；
- 输出示例：`>=1.5.0 <2.0.0-0`；`false`；`disjoint: >=2.0.0 ∩ <2.0.0 = empty`。

与 npm `semver` 7.7.4 的开发期差分验证（脚本未入库，仅用于校对语义）：

- 30 个 range 规范化用例语义一致；剩余差异只是 `^0` / `^0.0` / `~0` / `~0.0` 省略冗余 `>=0.0.0`、精确预发布打印 `=`、`||` 空格等格式差异；
- 160 个 `satisfies` 用例 **0 差异**（含预发布 opt-in 规则）；
- 288 个 `overlaps` / `subset` 组合 **0 差异**。

## 6. 非目标与限制

- 不做 registry、网络下载、自动升级；resolver 只针对调用方提供的内存 catalog。
- 不实现 npm/Cargo/Ruby 的全部 range 语法差异。
- `subset` 对多段并集是保守判断：不会误判为包含，但可能把「被多段并集覆盖」判为 false。
- 不做 GUI/渲染器；没有性能基准。

## 7. 原创、许可证与 AI

- 原创 MoonBit 实现；未复制第三方代码。
- MIT 许可证。
- AI 参与代码草稿、测试与文档；目标、边界、测试断言与发布决定由参赛者负责，详见 `AI_USAGE.md`。

## 8. 链接

- 仓库：https://github.com/2200m-hh/moonbit-semver
- 约束代数 CLI：`src/cmd_algebra/main.mbt`
- 证据：`moon test` 97/97；`moon check --deny-warn`；CI 工作流。
