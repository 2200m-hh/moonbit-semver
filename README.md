# moonbit-semver

MoonBit 的**版本约束代数与依赖冲突解释**工具，内置一个无第三方依赖的 SemVer 2.0.0 核心。

> 十二月赛定位：这不是「又一个 SemVer 解析器」。`moonsver` 已经覆盖标准解析、任意精度、四种 range 语法与 bump；本项目把解析当作基础设施，新增的是 **range 代数、冲突最小集、约束解释、发布审计与锁文件校验**。

## 为什么做

一个依赖图里通常不止一条版本约束。真正难回答的不是「1.9.0 是否满足 `^1.2.3`」，而是：

- `^1.2.3` 和 `>=1.5.0` 有没有交集？
- `^1.2.3` 和 `^2.0.0` 为什么冲突？
- `^1.2.3` 是否被 `>=1.0.0` 包含？
- 冲突报告里的两条声明，具体是哪两段区间不相容？

SemVer 解析器能回答第一层；约束代数回答后三层。

## 新增能力（与 `moonsver` 的边界）

| 能力 | `moonsver` | 本项目 |
|---|---|---|
| 严格解析、优先级、build metadata | ✅ | ✅（作为基础设施） |
| npm/Cargo/Ruby/strict 四种 range 语法 | ✅ | ❌ 不重复实现 |
| `satisfies` / `max_satisfying` / `min_satisfying` | ✅ | ✅ |
| `intersect(r1, r2)` 区间交集 | ❌ | ✅ |
| `overlaps(r1, r2)` 冲突检测 | ❌ | ✅ |
| `subset(r1, r2)` 包含判断 | ❌ | ✅（多段并集为保守判断） |
| `explain(r1, r2)` 冲突解释 | ❌ | ✅ |
| resolver 最小冲突集 + 代数解释 | ❌ | ✅ |
| 发布审计 / 策略门禁 / 锁文件校验 | ❌ | ✅ |

## 快速开始

```bash
moon check --deny-warn
moon test --target js --deny-warn

# 两个约束的交集
moon run src/cmd_algebra --target js -- intersect "^1.2.3" ">=1.5.0"
# >=1.5.0 <2.0.0-0

# 冲突检测
moon run src/cmd_algebra --target js -- overlaps "^1.2.3" "^2.0.0"
# false（exit 1）

# 包含判断
moon run src/cmd_algebra --target js -- subset "^1.2.3" ">=1.0.0"
# true

# 解释
moon run src/cmd_algebra --target js -- explain "^1.2.3" "^2.0.0"
# disjoint: >=1.2.3 <2.0.0-0  ∩  >=2.0.0 <3.0.0-0 = empty
```

依赖求解与冲突报告：

```bash
moon run src/cmd_resolve --target js
moon run src/cmd_resolve --target js -- conflict
moon run src/cmd_resolve --target js -- manifest '<json>'
```

`conflict` 现在会多出一段 `range algebra:`，直接指出哪两条声明不相容：

```text
no selection satisfies all requirements; conflicting declarations:
- web-framework >=2.0.0
- web-framework <2.0.0
range algebra:
  - disjoint: >=2.0.0  ∩  <2.0.0 = empty
```

## API

### SemVer 核心

| 函数 | 说明 |
|---|---|
| `parse(String) -> Result[Version, String]` | 严格解析，失败返回可读错误 |
| `compare(Version, Version) -> Int` | `-1 / 0 / 1`，忽略 build metadata |
| `to_string(Version) -> String` | 规范化输出 |
| `is_valid(String) -> Bool` | 快速合法性判断 |
| `compare_text(String, String) -> Result[Int, String]` | 字符串直接比较 |

### Range

| 函数 | 说明 |
|---|---|
| `parse_range(String) -> Result[Range, String]` | 常用比较形式、`^`、`~`、通配符、连字符、`\|\|` |
| `satisfies(Range, Version) -> Bool` | 单版本匹配 |
| `range_to_string(Range) -> String` | 规范化 comparator 形式 |

### 约束代数（新增）

| 函数 | 说明 |
|---|---|
| `intersect(Range, Range) -> Range` | 两个 range 的交集；不相交返回空 range |
| `overlaps(Range, Range) -> Bool` | 是否存在同时满足两者的版本 |
| `subset(Range, Range) -> Bool` | 左边是否被右边包含；多段并集为保守判断 |
| `equivalent(Range, Range) -> Bool` | 双向包含 |
| `is_empty_range(Range) -> Bool` | 是否为空 |
| `algebra_to_string(Range) -> String` | `empty` / `*` / comparator 形式 |
| `explain(Range, Range) -> String` | `overlap: ...` 或 `disjoint: ... = empty` |

### 依赖工具

| 函数 | 说明 |
|---|---|
| `resolve` / `resolve_detailed` | 传递依赖求解；失败时返回最小冲突集 + 代数解释 |
| `format_lockfile` | 按包名排序的可复现锁文件 |
| `classify_change` / `is_breaking` / `change_report` | 发布兼容性审计 |
| `parse_manifest` / `resolve_manifest` | JSON 清单解析与求解 |
| `parse_policy` / `evaluate_change` / `evaluate_series` | 可配置发版门禁 |
| `parse_lockfile` / `verify_lockfile` | 锁文件与清单一致性校验 |

## 项目结构

```text
moonbit-semver/
├── src/
│   ├── version.mbt        # SemVer 解析与比较（基础设施）
│   ├── range.mbt          # range 解析与匹配
│   ├── algebra.mbt        # 区间归一化、交集、重叠、包含、解释
│   ├── resolve.mbt        # 传递依赖求解 + 最小冲突集 + 代数提示
│   ├── audit.mbt          # 变更分级与多约束审计
│   ├── manifest.mbt       # JSON 清单
│   ├── policy.mbt         # 发版门禁
│   ├── verify.mbt         # 锁文件校验
│   ├── cmd/               # 版本比较 CLI
│   ├── cmd_algebra/       # 约束代数 CLI
│   ├── cmd_resolve/       # 求解器 / 冲突报告 CLI
│   └── cmd_gate/          # 门禁 / 锁文件校验 CLI
├── examples/ci-gate/      # 下游 CI 消费者样例
└── .github/workflows/ci.yml
```

## 验证

```bash
moon check --deny-warn
moon test --target js --deny-warn
```

当前结果：

- **97/97 测试通过**（主库 + `ci-gate` 样例）。
- 有效非测试源码 **2,759 行**（原始 3,296 行；含注释/空行）。
- `moon check --deny-warn`、CI 全绿。

## 边界与非目标

- **不做完整包管理器**：没有 registry、网络下载、自动升级；`resolve` 只针对调用方提供的内存 catalog。
- **不重复 `moonsver` 的四种 range 语法**：本项目支持常用 comparator/caret/tilde/wildcard/hyphen/`||`，不实现 npm/Cargo/Ruby 的全部语法差异。
- **`subset` 对多段并集是保守判断**：不会把不包含误判为包含；但可能把「被多段并集覆盖」判为 false。
- **不做 GUI/渲染器**。
- 没有性能基准，不声称吞吐/内存优于其他实现。

## 与旧版的关系

仓库保留了十月/十一月赛的 SemVer 核心、resolver、audit、policy、verify 代码；十二月新增 `algebra.mbt`、`cmd_algebra`、resolver 代数提示与对应测试。旧代码不是本期新增，申报时只把新增部分算作本期贡献。

## 许可证与 AI

- MIT。
- AI 参与范围、人工责任与修正记录见 `AI_USAGE.md`。
- 本项目为原创实现，未复制第三方代码；`moonsver` 仅作为生态对照与边界说明。
