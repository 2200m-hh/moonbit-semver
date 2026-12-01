# moonbit-semver

一个用 MoonBit 编写、零第三方依赖的 Semantic Versioning 2.0.0 解析与比较库。

该项目为 2026 MoonBit 国产基础软件生态开源大赛 · 十一月黑客松而做，目标是提供一个边界清晰、可测试、可维护的小而实的基础组件。

## 功能

- 严格解析 `MAJOR.MINOR.PATCH[-PRERELEASE][+BUILD]`。
- 校验数字标识符无前导零，预发布标识符字符集合法。
- 按 SemVer 2.0.0 规则比较优先级：主版本/次版本/修订号逐项比较，预发布版本低于正式版本，数字标识符按数值比较，字母数字标识符按字典序比较。
- 保留 build metadata，但按规范在比较时忽略它。
- 数字分量用规范化字符串存储，任意长度都不溢出（SemVer 对数字无大小上限）。
- 提供可传参的 CLI demo、依赖求解演示、JSON 清单解析、发布门禁演示、82 组测试（主库 75 + 下游样例 7）与 GitHub Actions CI，并附带一个可运行的 `examples/ci-gate` 下游项目样例。
- 提供发布兼容性与多约束审计模块：变更分级、breaking 判定、批量版本报告与多范围交集筛选。

## 目录结构

```
moonbit-semver/
├── moon.mod                  # 模块配置
├── moon.work                 # workspace：主库 + examples/ci-gate
├── README.md                 # 项目说明
├── PROJECT_PROPOSAL.md       # 报名用一页项目说明
├── AI_USAGE.md               # AI 使用说明（赛事验收项）
├── CHANGELOG.md
├── CONTRIBUTING.md
├── DEVELOPMENT_LOG.md        # 开发过程记录
├── SUBMISSION_INFO.md        # 报名与领奖操作卡
├── LICENSE                   # MIT
├── src/
│   ├── moon.pkg              # 库包
│   ├── version.mbt           # 核心解析与比较
│   ├── range.mbt             # 版本范围表达式
│   ├── bump.mbt              # 版本递增与元数据变换
│   ├── inspect.mbt           # 版本集合排序、筛选与分组
│   ├── format.mbt            # 构造与渲染
│   ├── audit.mbt             # 发布兼容性与多约束审计
│   ├── resolve.mbt           # 传递依赖求解、冲突最小集与锁文件渲染
│   ├── manifest.mbt          # JSON 清单解析与校验
│   ├── policy.mbt            # 可配置发版门禁策略
│   ├── verify.mbt            # 锁文件与清单一致性校验
│   ├── version_test.mbt      # 核心测试
│   ├── spec_test.mbt         # 规范一致性测试
│   ├── extensions_test.mbt   # 扩展模块测试
│   ├── audit_test.mbt        # 审计模块测试
│   ├── resolve_test.mbt      # 依赖求解测试
│   ├── manifest_test.mbt     # JSON 清单测试
│   ├── policy_test.mbt       # 发版门禁测试
│   ├── verify_test.mbt       # 锁文件校验测试
│   ├── cmd_resolve/
│   │   └── main.mbt          # 求解器演示（成功 / 冲突两种场景）
│   ├── cmd_gate/
│   │   └── main.mbt          # 门禁演示（策略 / 锁文件校验）
│   └── cmd/
│       ├── moon.pkg          # 可执行 CLI
│       └── main.mbt
examples/
└── ci-gate/                  # 下游项目样例（独立模块，workspace 成员）
    ├── moon.mod
    ├── manifest.json
    ├── lockfile.txt
    ├── ci.sh
    └── src/
        ├── main.mbt          # solve / check / policy / all
        └── gate/             # 门禁逻辑 + 7 组测试
└── .github/
    ├── ISSUE_TEMPLATE/
    │   ├── bug_report.md
    │   └── feature_request.md
    └── workflows/
        └── ci.yml
```

## 本地验证

安装 MoonBit 工具链后，在项目根目录执行：

```bash
moon check                 # 类型检查
moon test --target js      # 运行测试（82 passed，含 ci-gate 样例 7 组）
moon run src/cmd --target js
moon run src/cmd --target js -- 1.0.0-beta.2 1.0.0-beta.11
moon run src/cmd_resolve --target js            # 打印可复现锁文件
moon run src/cmd_resolve --target js -- conflict # 打印冲突最小集
moon run src/cmd_resolve --target js -- manifest '<json>' # 读取 JSON 清单求解
moon run src/cmd_gate --target js            # 打印发布门禁报告
moon run src/cmd_gate --target js -- verify  # 校验锁文件与清单
```

> 说明：在部分受限环境中 Wasm 测试运行器可能缺少运行库，此时用 `--target js` 走 Node.js 后端即可正常执行；这不改变代码本身。

CLI 支持两个位置参数，缺省时演示 `1.0.0-alpha < 1.0.0`；也支持 `--help` 与 `--version`。`src/cmd_resolve` 是独立的求解器演示：默认场景输出按包名排序的锁文件，`conflict` 场景输出最小冲突声明集；`src/cmd_gate` 演示发版门禁：默认输出策略判定报告，`verify` 校验锁文件，`bad` 展示失败门禁（退出码 1）。

预期输出：

```
1.0.0-alpha  <  1.0.0
1.0.0-beta.2  <  1.0.0-beta.11
```

## API 示例

```moonbit
let v = @moonbit-semver.parse("1.0.0-alpha.1+build.5").unwrap()
println(@moonbit-semver.to_string(v))

let a = @moonbit-semver.parse("1.0.0-beta.2").unwrap()
let b = @moonbit-semver.parse("1.0.0-beta.11").unwrap()
println(@moonbit-semver.compare(a, b)) // -1

println(@moonbit-semver.is_valid("1.0.0+01")) // true
println(@moonbit-semver.compare_text("1.0.0-alpha", "1.0.0")) // Ok(-1)

let range = @moonbit-semver.parse_range(">=1.2.0 <2.0.0").unwrap()
println(@moonbit-semver.satisfies(range, @moonbit-semver.parse("1.9.0").unwrap())) // true
```

核心 API：

| 函数 | 说明 |
| --- | --- |
| `parse(String) -> Result[Version, String]` | 解析版本字符串，失败时返回可读错误 |
| `compare(Version, Version) -> Int` | 返回 `-1 / 0 / 1`，分别表示小于/等于/大于 |
| `to_string(Version) -> String` | 输出规范化版本字符串 |
| `is_valid(String) -> Bool` | 快速判断输入是否为合法 SemVer 2.0.0 |
| `compare_text(String, String) -> Result[Int, String]` | 直接比较字符串，错误会标明是哪一侧非法 |

其余公开 API 覆盖八类扩展能力：范围解析与匹配（`parse_range` / `satisfies` / `satisfies_text` / `range_to_string` / `range_group_count`）、版本递增与元数据变换（`bump_major` / `bump_minor` / `bump_patch` / `with_prerelease` / `with_build` 等）、版本集合处理（`sort_versions` / `filter_satisfying` / `group_by_core` / `deduplicate` 等）、构造与渲染（`from_components` / `to_json` / `to_slug` / `format_table` 等）、发布审计（`classify_change` / `is_breaking` / `breaking_reason` / `change_report` / `excluded_by_text` / `satisfies_all_text` / `find_compatible_text`）、传递依赖版本求解（`resolve` / `resolve_detailed` / `format_lockfile`）、JSON 清单解析（`parse_manifest` / `resolve_manifest`）、可配置门禁与锁文件校验（`default_policy` / `strict_policy` / `parse_policy` / `evaluate_change` / `evaluate_series` / `all_allowed` / `format_policy_report` / `parse_lockfile` / `verify_lockfile` / `verify_lockfile_ok` / `format_verify_report`）。合计 72 个公开函数。

数据类型：

```moonbit
#derive(Eq, Debug)
pub(all) struct Version {
  major : String
  minor : String
  patch : String
  pre : Array[String]
  build : Array[String]
}
```

`Version` 派生了 `Eq` 和 `Debug`，可直接比较与打印。注意两种「相等」的区别：

- `v1 == v2` 是结构相等，build metadata 也参与比较；
- `compare(v1, v2) == 0` 是 SemVer 优先级相等，按规范忽略 build metadata。

例如 `1.0.0+build.1` 与 `1.0.0+build.2` 优先级相等（`compare` 返回 `0`），但结构不相等（`==` 返回 `false`）。

ASCII 排序不依赖 MoonBit 内置的字符串比较运算符：标识符按码点逐位比较。这是为了严格满足规范第 11 条，同时避免不同后端实现差异。

## 边界与非目标

- 版本范围仅支持常用比较形式（`>=` / `<` / `^` / `~` / 通配符 / 连字符 / `||`），不实现完整包管理器语义。
- 不实现版本排序的网络分发或包管理逻辑。
- 不引入任何第三方依赖，保证可审计和可复现。

## 开源与 AI 使用

- 许可证：MIT，见 `LICENSE`。
- AI 参与方式与目标、路径、质量责任划分见 `AI_USAGE.md`。
- 本项目为原创实现，未移植其他语言代码，未复制第三方实现。

## 提交前清单（给参赛者）

1. 已为本仓库填入 GitHub ID `2200m-hh`：`moon.mod` 的 `name` / `repository` 与 `src/cmd/moon.pkg` 的 import 均已同步。若你把本项目复制到别的账号下，需要同步改这三处并重跑 `moon check`。
2. 在 GitHub 新建公开仓库 `moonbit-semver`，把本地仓库推送上去。
3. 在 GitHub 上创建 2 个 Issue（一个 bug 报告、一个功能建议）和 1 个真实 Pull Request（例如补充测试用例），保留 review 与合并记录。
4. 按赛事官网飞书表单报名，填入公开仓库地址与 `PROJECT_PROPOSAL.md`。
5. 加入赛事微信群并把群昵称改为你的 GitHub ID（影响奖金发放）。
6. 完整规则核对见 `E:\WorkBuddy\COMPLIANCE_CHECK.md`；不要一稿多投，不要用他人作品。
