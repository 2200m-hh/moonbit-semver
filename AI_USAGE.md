# AI 使用说明

本项目响应赛事规则中「AI 可解释」的验收要求，公开说明 AI 参与范围与责任边界。

## 1. 使用的 AI 工具

- WorkBuddy（内置编码助手）：代码草稿、测试、文档整理与规则核对。

## 2. AI 参与的部分

| 环节 | AI 做了什么 | 参赛者负责什么 |
|---|---|---|
| 定位调整 | 对比 `moonsver` 的能力，提出「约束代数 + 冲突解释」而不是重复 SemVer 解析 | 确认这个定位不与 `moonsver` 重叠，且一个月内可完成 |
| 代码 | 起草 `algebra.mbt`（区间归一化、交集、重叠、包含、解释）、`cmd_algebra` 与 resolver 的代数提示 | 能解释开闭边界、空区间判定、`subset` 为什么对多段并集是保守判断 |
| 测试 | 起草 9 组代数测试，覆盖交集、disjoint、`*`、exact pin、边界、subset、equivalent、explain | 能说明每个断言对应的区间语义，而不是只看测试通过 |
| 文档 | 整理 README、项目说明、变更记录与 AI 使用说明 | 确认文档与代码一致；若表单要求申报书本人撰写，需本人重写，不能直接提交本文件 |

## 3. AI 没有替代的判断

- 是否把项目重新定位为「约束代数」，而不是继续做第二个解析器。
- 是否保留旧的 SemVer/resolver/audit 代码，只把新增模块算作本期贡献。
- `subset` 的保守语义、`overlaps` 的退出码、CLI 的参数约定。
- 开源许可证、样本/竞品对比、最终提交内容。
- 对代码正确性、可维护性与提交结果负全部责任。

## 4. 出错与修正

| 问题 | 发现方式 | 修正 |
|---|---|---|
| `Interval` 字段默认不可变，编译报 `record field lower is immutable` | `moon check --deny-warn` 直接报错 | 字段改为 `mut`，局部变量去掉多余的 `mut` |
| 旧 `PROJECT_PROPOSAL.md` 一边写「支持依赖求解」一边把「依赖解析」列为非目标 | 人工对照 §2/§3 | 重写项目说明，明确 resolver 是已有能力，本期新增是代数与解释 |
| 旧 README 把「SemVer 解析器」当主卖点，和 `moonsver` 正面重叠 | 与 `moonsver` README 逐项对比 | README 第一屏改为「约束代数 + 冲突解释」，解析降为基础设施 |
| `subset` 对多段并集可能保守返回 false | 设计时明确边界，未伪装成完备判定 | README/API 注释写明「不会误判为包含，但可能漏判」 |

## 5. 质量控制

1. `moon check --deny-warn`：0 错误、0 警告。
2. `moon test --target js --deny-warn`：97/97 通过。
3. CLI 手测：`intersect` / `overlaps` / `subset` / `explain` 的输出与退出码。
4. `cmd_resolve -- conflict` 的输出包含 `range algebra:` 与具体 disjoint 区间。
5. 人工核对 README、项目说明中的数字（97、2,759、3,296）与 `moon test` / 行数脚本一致。

## 6. 备注

AI 是生产工具；参赛者是作品作者，对目标、边界、质量与提交内容负责。`PROJECT_PROPOSAL.md` 是项目工作说明，不是可直接提交的申报正文；若报名表要求「不要使用 AI 编写」，必须由本人改写后再提交。
