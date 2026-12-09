# 报名操作卡（十二月）

> 这是第二个项目的工作卡，不是申报正文。先保证 `moon-xmind-codec` 的审核/验收，再决定是否提交这个项目。

## 1. 关键信息

| 项目 | 内容 |
| --- | --- |
| 赛事 | 2026 MoonBit 国产基础软件生态开源大赛 · 十二月黑客松 |
| 官网 | https://moonbitlang.github.io/Hackathon2026/ |
| 报名表 | https://bxup9uklfcb.feishu.cn/share/base/form/shrcnWUMlgpbwHaXgzV7HmNhNhg |
| 仓库 | https://github.com/2200m-hh/moonbit-semver |
| 月度支持 | 初审通过后 300 元 Token + 验收通过后 500 元完成支持 |
| 参赛方向 | 新项目申报-参与季度评选；**不要选“已有项目维护”**（维护赛道不参与月度奖励） |

## 2. 提交前必须确认

- [ ] 本期新增代码已推送：`algebra.mbt`、`cmd_algebra`、resolver 代数提示、测试。
- [ ] `moon check --deny-warn` 通过。
- [ ] `moon test --target js --deny-warn`：97/97。
- [ ] README 第一屏是“约束代数 + 冲突解释”，不是“又一个 SemVer 解析器”。
- [ ] 项目说明承认 `moonsver` 已覆盖基础解析，明确本期新增边界。
- [ ] 仓库在 12 月 1 日之后有连续、非空提交（不要一次性堆）。
- [ ] 表单里的项目申报书由本人写，不能直接上传 `PROJECT_PROPOSAL.md`。

## 3. 不要做

- 不要选“已有项目维护”：它走季度评选，不参与月度 300+500。
- 不要重复实现 npm/Cargo/Ruby range 语法；`moonsver` 已覆盖。
- 不要 force-push 或改历史。
- 不要把同一个项目拆成多个申报。

## 4. 提交后的动作

- 工作日 24h 内查邮箱（含垃圾箱）。
- 进赛事群，昵称改 GitHub ID `2200m-hh`。
- 初审通过后第二天，用报名 GitHub 账号注册 MoonBit365 领 Token。
- 保留提交回执与审核邮件截图。
