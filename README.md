# better-explain

面向人的回答与沟通技能（Claude Code 插件 / Skill），适用于所有对话场景；技术场景额外加强证据与可视化要求。

让 Agent 基于可验证的项目事实，把复杂问题（技术或非技术）转化为**结论先行、通俗易懂、可视化（按需）、有决策价值**的输出，帮助读者快速理解、判断影响、比较方案并作出决定。简单问答与执行任务直接给结果，不强行套模板。

## 能力

1. **信息组织**：结论先行，按后果选材，简短优先（简单问题几句话、复杂讲解目标 ≤1000 字/上限 1500 字）；默认读者是"忙碌、懂业务但不熟代码实现"的人；按"一周后忘了对话也能看懂"来写。简单问题直接答，不硬套模板。
2. **可视化表达**：按关系类型选择架构图、时序图、流程图、状态图、前后对比或对比表（Mermaid / ASCII），默认至多一图一表；故障类图同时画正常与异常路径；图要一屏看完、顺序有依据。
3. **通俗解释**：先人话后真名，用按题裁剪的四步叙事（要点标题 → 是什么+小例子 → 前后/选项对比 → 具体后果与选择）讲清"为什么这样设计、解决什么问题、产生什么影响"；主文真实名克制，其余放证据区。
4. **决策辅助**：比较方案的收益、代价、风险、适用条件（四维必答、列可合并），给出明确推荐、依据与改选条件；只有一个可行选项时说明原因，不凑数。
5. **事实可验证**：所有结论、图表和数字都能追溯到代码/配置/测试/文档或原始材料；引用前确认来源确实支撑结论（优先定义/实现点），绝对量词要回查，用户复现步骤要对照代码，区分已验证、推断和未知，不编造、不虚构链接、不泄露敏感信息。
6. **正反示例**：内置中文 GOOD/BAD 示例库、改写示例与完整成品示例，帮助准确掌握好输出与坏输出的边界。

## 结构

```
better-explain/
├── .claude-plugin/
│   ├── plugin.json                 # 插件元数据
│   └── marketplace.json            # 自包含 marketplace 清单
├── skills/better-explain/
│   ├── SKILL.md                    # 技能主文档
│   └── references/
│       ├── examples.md             # 中文 GOOD/BAD、改写与完整成品示例（按小节查）
│       ├── visualization.md        # 图型选择、Mermaid/ASCII 模板与语法陷阱
│       ├── decision-guide.md       # 决策简报与对比表方法
│       ├── explanation-patterns.md # 场景骨架、短解释、深浅改写
│       └── grounding-checklist.md  # 查证流程、专项核对动作与真实性守则
├── hooks/
│   ├── hooks.json                  # 插件自动注册的 UserPromptSubmit + SessionStart hooks
│   └── user-prompt-submit.md       # 每轮注入的精简沟通准则
└── scripts/
    ├── inject-context.sh           # UserPromptSubmit hook 脚本（每轮精简准则）
    ├── always-on.sh                # SessionStart hook 脚本（flag 存在时按段注入完整 SKILL.md）
    └── install-hook.sh             # 手动安装/卸载（不使用插件市场时的备选）
```

## 安装

### 方式一：通过 Claude Code 插件市场安装（推荐）

```bash
claude plugin marketplace add hfwang0318/better-explain
claude plugin install better-explain@better-explain
```

也可以在 Claude Code 内执行：

```text
/plugin marketplace add hfwang0318/better-explain
/plugin install better-explain@better-explain
```

本地开发时可以直接使用仓库路径：

```bash
claude plugin marketplace add /path/to/better-explain
claude plugin install better-explain@better-explain
```

插件启用后会自动加载：

- `skills/better-explain/SKILL.md` 及 `references/`（按需读取）
- `hooks/hooks.json` 注册的两条 hook：
  - `UserPromptSubmit`：每轮运行 `scripts/inject-context.sh`，注入精简沟通准则
  - `SessionStart`（`startup|resume|clear|compact`）：运行 `scripts/always-on.sh`（1–4 分段），仅在 flag 文件存在时注入完整 `skills/better-explain/SKILL.md` 的各个分段

卸载或停用：

```bash
claude plugin disable better-explain
claude plugin uninstall better-explain
claude plugin marketplace remove better-explain
```

### 方式二：手动安装技能与 hooks（备选）

```bash
./scripts/install-hook.sh
```

脚本会创建 `~/.claude/skills/better-explain` 软链，并备份 `~/.claude/settings.json` 后幂等地写入与插件相同的两条 hook。卸载：

```bash
./scripts/install-hook.sh --uninstall
```

手动安装可在隔离目录测试：

```bash
CLAUDE_HOME=/tmp/claude-test ./scripts/install-hook.sh
CLAUDE_HOME=/tmp/claude-test ./scripts/install-hook.sh --uninstall
```

需要恢复旧配置时，把生成的 `settings.json.bak-better-explain-*` 备份复制回 `settings.json`。脚本和 hook 依赖 `python3` 生成/更新 JSON；缺失时会给出明确报错。

验证 hook 输出：

```bash
bash scripts/inject-context.sh | python3 -m json.tool
```

应输出包含 `hookSpecificOutput.additionalContext` 的 JSON。安装或修改 hook 后重启或重新加载 Claude Code 使其生效。

### Always-on：通过 flag 文件强制注入完整技能（可选）

参考 `i-have-adhd` 的 opt-in 方式，在 Claude 配置目录创建一个特定命名文件即可启用完整技能常驻：

```bash
touch ~/.claude/.better-explain-always
```

如果使用自定义配置目录，请在该目录下创建：

```bash
touch "$CLAUDE_CONFIG_DIR/.better-explain-always"
```

启用后，`SessionStart` hook 会在会话启动、恢复、清除以及**上下文压缩（compact）后**重新注入完整 `SKILL.md`。Claude Code 会把单条 hook 的 `additionalContext` 截断在 8000 字符 / 200 行以内，因此 `hooks/hooks.json` 注册多个 `SessionStart` hook，分别调用 `scripts/always-on.sh 1..4`。脚本按 `##` 章节把完整 SKILL.md 拆成多个安全分段（当前为 3 段，最大一段约 5.3k 字符 / 123 行），Claude Code 会合并各 hook 的 `additionalContext`，从而把完整内容放进上下文且不被截断。`references/` 仍按 SKILL.md 的指示按需加载。未创建该文件时 hook 静默退出，不改变默认行为。

关闭常驻：

```bash
rm ~/.claude/.better-explain-always
```

验证脚本输出（需先创建 flag，可分别检查各段）：

```bash
CLAUDE_CONFIG_DIR=/tmp/claude-test sh scripts/always-on.sh 1 | head -20
CLAUDE_CONFIG_DIR=/tmp/claude-test sh scripts/always-on.sh 2 | head -5
```

## 工作方式

- **每轮轻量层**：`hooks/user-prompt-submit.md` 每轮注入约十余行准则，开销很小，覆盖所有对话场景（技术解释、方案选择、日常问答、建议、汇报、写作与整理）；简单问题直接答，不强行套模板。
- **完整技能层**：遇到复杂讲解、方案决策或故障复盘时，Agent 加载 `SKILL.md`，并按任务只加载 1 个主参考（见 SKILL.md 的参考文件表），不必通读全部 `references/`。若启用了 Always-on flag，完整 `SKILL.md` 会在每个新会话及上下文压缩后按段自动重新注入，覆盖全部对话场景。
- 技能与 hook 均要求先查实事实再表达；技术任务的输出默认包含"技术细节与证据"供追溯。
