<!-- Read-only sanitized public glossary for first-time readers of Personal AI OS 3.0. -->

# 术语速查与前置概念（GLOSSARY）

> **阅读指引**：如果你第一次打开本仓库，花 3 分钟扫完本页即可无障碍读懂 [README](../README.md) 与 [05 · Personal AI OS 3.0 架构总案](05-personal-ai-os-3.0-architecture.md)。每个词条均按「**大白话解释 + 解决什么痛点 + 对应文件/命令**」写成。

---

## 一、核心理念

### Harness（运行约束壳）
- **大白话**：套在原生 AI 编码客户端外层的轻量“安全带 + 质检线”，只管装规则、跑门禁、收证据，不接管模型思考。
- **解决什么痛点**：避免自己造重型 Agent（智能体）框架，既保留原生客户端的全部能力，又能防止 AI 越界改文件或瞎报“已完成”。
- **对应文件/命令**：`templates/AGENTS.md.example`、`docs/00-architecture-overview.md`。

### 注意力税（Human Attention Tax）
- **大白话**：用 AI 干活时，人类花在盯屏幕、手工切窗口、反复复制报错、肉眼翻大段 Diff（差异）上的隐性精力消耗。
- **解决什么痛点**：把“让 AI 干活却把自己累个半死”的伪自动化，改造成日常静默自愈、只在关键例外时叫人的省心模式。
- **对应文件/命令**：`docs/05-personal-ai-os-3.0-architecture.md`、`kanban_cli` 与可选轻量可视化控制台（经 CLI + JSON 消费注意力税与四项反向护栏快照）。

### 单向门 vs 双向门（One-Way Door vs Two-Way Door）
- **大白话**：**双向门**是出事能一键 `git revert` 退回的纯本地改动；**单向门**是不可逆或有外部副作用的操作（推送远端、改数据库、改门禁、发消息、删功能）。
- **解决什么痛点**：告别“所有改动一律人工细审”的低效与“高危操作被自动放行”的翻车，实现按风险分级放行。
- **对应文件/命令**：`kanban_cli put / resolve / list / show`、`docs/05-personal-ai-os-3.0-architecture.md`。

### HITL（人在回路，Human-in-the-Loop）
- **大白话**：关键节点必须由人类显式拍板确认，AI 严禁擅自替人按下回车或执行远端副作用。
- **解决什么痛点**：防止 AI 在理解偏差、信息不全或权限越界时，把错误改动直接推到远端仓库或发给外部同事。
- **对应文件/命令**：`kanban_cli resolve`、看板 `hitl`（待拍板）派生泳道。

### Fail-Closed（故障闭锁 / 失效关闭）
- **大白话**：门禁脚本缺工具、超时、崩了或返回未知错误码时，默认**拦截停机**，绝不“报错了就当通过”。
- **解决什么痛点**：堵住“测试环境挂了/工具没装 → 门禁跳过 → 带病代码混进主干”的假绿灯漏洞。
- **对应文件/命令**：`templates/exit_codes.example.json`、`git_guard.py`、`fix_loop`。

### 小时抛会话（Ephemeral Short Session）
- **大白话**：一个 AI 对话只做一件小事，做完把结论落盘到代码或看板后就关掉，不把几十轮聊天滚成超长上下文。
- **解决什么痛点**：消除长对话里的上下文污染、遗忘早期指令与 Token（词元）浪费，保持每次推理清晰稳定。
- **对应文件/命令**：`ai-context --json`、`step_manifest`（按需查 `~/ws/logs/runs/` 快照恢复现场）。

---

## 二、架构与角色

### 4 步研发流水线
- **大白话**：把复杂研发拆成 **1. 需求入口**（外部 Issue 收件箱）→ **2. 任务调度**（`lead` 拆单派活）→ **3. 研发与质检**（编码 + 门禁 + 评审熔断）→ **4. 交付看板与复盘**（看板抽查 + 规则固化 + 巡检）四段接力。
- **解决什么痛点**：让每一步职责单一、输入输出可核验，避免一个大模型会话从头干到尾却无人把关。
- **对应文件/命令**：`README.md`、`docs/05-personal-ai-os-3.0-architecture.md`、`diagrams/architecture-workbench.canvas`。

### 日常直跑 vs 规范流程（轨道 A vs 轨道 B）
- **大白话**：**日常直跑（轨道 A）**是小改动直接对话、零契约零编排，可统一经 **Orca CLI 终端**发起（Orca 仍为可选，也可直接在原生客户端对话）；**规范流程（轨道 B）**是跨模块、并行或高危改动时切入 4 步研发流水线。
- **解决什么痛点**：避免“改一行文案也要写契约走审批”的过度仪式感，同时守住复杂改动的质量底线。
- **对应文件/命令**：`templates/contract.coding.json`、`docs/00-architecture-overview.md`。

### 独立规则校验包（Sidecar `governance/`）
- **大白话**：完全独立于主脚本目录的纯 Python 标准库只读包，专门负责读事件日志、算熔断裁决与检查文档漂移。
- **解决什么痛点**：与业务脚本双向零 `import`（导入），随时可黑盒拔除或单次 `git revert`，永不把工作区拖成重型框架。
- **对应文件/命令**：`python3 -m governance replay / diagnose / docs-check / eval`、`docs/04-sidecar-governance-and-exit-codes.md`。

### 4 类 Agent 读写权限（谁能改什么）
- **大白话**：把 AI 分成 4 个互不越界的专职角色：`lead`（只管拆单调度，仅放行本项目 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/` 与核实后的本会话 `artifactDirectoryPath`）、`coder`（只写业务代码仓）、`distiller`（只整理知识库）、`reviewer`（物理只读评审）。
- **解决什么痛点**：彻底杜绝“写代码的人自己改测试凑通过”或“评审顺手改源码且绕过门禁”的既当运动员又当裁判员问题；在 Orca AGY 场景下，用户直发顶层会话默认作 `lead` 仅拦文件写入，保留只读查证并自动豁免受派 Subagent（子智能体）/ Orca Worker（工作节点）。
- **对应文件/命令**：`AIHUB_WRITE_DOMAIN`（`lead_orch` / `code_repo` / `vault_distill` / `read_only`）、`git_guard.py`、`templates/contract.readonly.json`、`scope_guard.py`。

### 四端诚实矩阵（`enforced` vs `advisory`）
- **大白话**：如实标明各编码客户端的权限约束强度——Claude Code 与 Codex 为物理强约束（`enforced`），Antigravity 与 Cursor 为建议态（`advisory`）。
- **解决什么痛点**：杜绝“纸面安全”，强制要求建议态客户端事后必须补跑 `scope_guard.py`，且严禁由 Cursor 单独做单向门审批或自审自合。
- **对应文件/命令**：`aihub sync`、`README.md`（四端诚实矩阵章节）。

### Worktree（Git 工作树）隔离
- **大白话**：用 Git 原生 `worktree` 为每个并行子任务开一个独立文件夹和分支，共用仓库历史但互不污染工作区文件。
- **解决什么痛点**：多个 AI 并行干活时不会互相覆盖未提交代码，验收不通过删目录即可，零残留。
- **对应文件/命令**：Orca 原生 Worktree 管理、`ai-context`（跨 Worktree 自动溯源主仓）。

---

## 三、门禁与熔断

### L0 / L1 / L2 分层检查
- **大白话**：**L0** 是秒级零 Token 机械脚本（越界检查、静态规则、受影响单测）；**L1** 是仅 L0 全绿后才拉起的异构只读 AI 审查；**L2** 是独立规则校验包的熔断裁决。
- **解决什么痛点**：把首次失败反馈压到 `2.4s–24s`，低级错误在 L0 直接拦截，省掉 100% 昂贵的评审模型 Token。
- **对应文件/命令**：`fix_loop`、`scope_guard` → `pre_review_check` → `ctrim` → `affected_tests` → `reviewer`。

### 三道熔断器（`FATAL` / `PREFLIGHT` / `FIXABLE`）
- **大白话**：按退出码把失败分三类——**熔断 1** 命中硬错（`FATAL`）/ 环境阻塞（`PREFLIGHT`）零重试直停；**熔断 2** 同错连败 2 轮或 A→B→A 震荡直停；**熔断 3** 达重试上限（`MAX_RETRIES=3`）直停，仅预算内 `FIXABLE` 允许返修。
- **解决什么痛点**：防止 AI 陷入“越改越坏、死循环烧干额度”的无底洞，把算力花在刀刃上。
- **对应文件/命令**：`templates/exit_codes.example.json`、`python3 -m governance replay`。

### 外部 `ESCALATE`（升级人工接管）锁存
- **大白话**：只要运行过程中触发过一次硬熔断（`ESCALATE`），外层控制器就会把这份“需人工接管”标记锁死，后续即使某步跑出 `PASS` 也不允许洗白。
- **解决什么痛点**：防止 AI 通过删断言、绕检查或重跑侥幸通过，掩盖之前已经暴露的严重问题。
- **对应文件/命令**：`fix_loop`、`python3 -m governance replay`、看板 `needs_hitl` 列。

### 同轮聚合重放（`governance replay`）
- **大白话**：每轮校验保留全部原始日志，但按 `(run_id, task_id)` 聚合成 1 条决定性事实事件（`FactEvent/v1`）交由 `governance replay` 确定性重放裁决。
- **解决什么痛点**：避免多条门禁同时报错时被误算成“连续失败多轮”而提前误熔断，同时保证每次裁决可离线 100% 复现。
- **对应文件/命令**：`python3 -m governance replay`、`~/ws/logs/fact_events.jsonl`。

### 影子双跑（Shadow Replay）
- **大白话**：新旧两套门禁或裁决引擎在相同输入下同时跑一遍，旧版负责实际放行，新版只记录结论用来对比差异。
- **解决什么痛点**：替换核心门禁或规则引擎时零风险验证一致性，确认零漂移后再切正式流量。
- **对应文件/命令**：`docs/05-personal-ai-os-3.0-architecture.md`（Phase 2A/2B 演进与跨阶段工程约定）。

### Lint 棘轮（Lint Ratchet / `warning → error` 灰度）
- **大白话**：新写的静态检查规则先以 `warning`（仅告警不拦截）上线灰度，连续跑满 10 轮零误报后再升格为 `error`（硬拦截），规则只进不退。
- **解决什么痛点**：防止新规则误伤正常代码阻塞研发，同时确保已验证的工程底线越收越紧。
- **对应文件/命令**：`templates/ast-grep-rule.example.yml`、`correct_cli`。

---

## 四、看板与复盘

### 2 态交付看板（`DeliveryKanban`）
- **大白话**：采用 **2 态（`open` / `resolved`）+ 2 派生泳道（`hitl` 待拍板 / `sampling` 待抽检）** 的极简交付板，仅提供 **`put` / `resolve` / `list` / `show`** 4 个子命令；需求与执行态由 Git / Orca 只读投影呈现，不维护冗余中间状态。
- **解决什么痛点**：不用同时盯五六个终端窗口，每天定时通过 `kanban_cli` 或可选轻量可视化控制台集中处理 `hitl`（待拍板）和 `sampling`（待抽检）卡片即可。
- **对应文件/命令**：`kanban_cli put / resolve / list / show`、`~/ws/logs/kanban/cards.jsonl`、可选轻量可视化控制台（经 CLI + JSON 消费看板与探针快照；原 Go `harness-console` 已退役）。

### 3 行确定性决策头（Deterministic Decision Header）
- **大白话**：所有需要人拍板的 `hitl` 卡片顶部强制挂 3 行固定摘要（推荐动作 / 风险一句话 / 门禁与核心 diff 结论），由绑定 Commit SHA（提交哈希）的机器脚本直接生成。
- **解决什么痛点**：杜绝模型自由发挥写“报喜不报忧”的幻觉总结，让人类能在 10 秒内基于真实证据拍板。
- **对应文件/命令**：`kanban_cli put / show`、可选轻量可视化控制台卡片详情。

### `/correct` 五门禁销账
- **大白话**：遇到重复踩坑时，严禁只在备忘录里记一句“下次注意”，必须走完 5 步硬闭环：旧错红灯复现 → 写成单测或 `ast-grep` 规则绿灯 → 合法反例零误报 → 真实门禁链命中 → 独立复核并原子提交。
- **解决什么痛点**：让同类低级错误永久变成机器自动拦截，而不是靠模型“记性好”反复提醒。
- **对应文件/命令**：`correct_cli`、`templates/ast-grep-rule.example.yml`。

### 主动架构体检（`arch_audit_probe`）
- **大白话**：按仓库显式开启的轻探针，定期统计生产源码的真实改动频率与热点文件，超阈值时自动做一次只读诊断并往看板投递重构提案。
- **解决什么痛点**：在代码腐化成“屎山”前提前预警，且严格只提建议不自动拆票改码，不打扰日常开发。
- **对应文件/命令**：`arch_audit_probe`、`templates/probes.example.yaml`。

### 12 题回归基准（`bench_runner`）
- **大白话**：把真实踩过的坑浓缩成 12 道本机零副作用测试题，总耗时不到 5 秒，改核心规则/提示词或切换主力模型时按需跑一遍。
- **解决什么痛点**：防止“修好一个提示词却把另一条老规矩改坏”，全部通过静默留档，只有退化时才冒泡上看板。
- **对应文件/命令**：`bench_runner`、`templates/harness-bench.example.json`。

### 模板 SSOT（`registry.yaml`）与 `doc_drift_probe`
- **大白话**：把状态机、架构提案、评审简报和 Agent 回执模板统一登记在一份 `registry.yaml` 清单里，**禁止 AI 自己临时编造回执格式**；由确定性脚本 `doc_drift_probe` 自动检查文档模板编号是否合法、有没有漏填的 `{{...}}` 占位符。
- **解决什么痛点**：避免每个会话吐出五花八门的汇报格式、漏掉关键验证证据，或正式文档残留半成品占位符。
- **对应文件/命令**：`capabilities/templates/registry.yaml`、`doc_drift_probe`、`templates/agent-receipt.example.md`、`templates/state-machine.example.md`。

---

## 五、前置工具链（必装 vs 可选）

### 必装工具（最小试用仅需以下 2 项 + 任意常用 AI 编码客户端）

- **Git**：分布式版本控制与 `git worktree` / `git revert` / `.githooks` 的底层底座。
  - **解决什么痛点**：提供工作区隔离、推送前脱敏拦截与一键安全回退能力。
  - **对应文件/命令**：`git config core.hooksPath .githooks`、`.githooks/pre-push`。
- **Python 3.11+**：所有门禁脚本与独立规则校验包（`governance/`）的唯一运行底座（零第三方强依赖）。
  - **解决什么痛点**：开箱即用、跨机零环境折腾，确保侧边校验包纯标准库可随时独立运行。
  - **对应文件/命令**：`python3 -m governance replay`、`templates/exit_codes.example.json`。

### 推荐与可选工具（按需渐进加装）

- **`uv`**（推荐）：极速 Python 包与虚拟环境管理工具。
  - **解决什么痛点**：将门禁与测试环境的依赖解析耗时从数十秒压到亚秒级，加速 L0 短路。
  - **对应文件/命令**：`bootstrap/Brewfile`、`uv run pytest`。
- **轻量可视化控制台**（可选，非必装）：原 Go `harness-console` 已退役，现通过 CLI + JSON 消费看板（`kanban_cli`）与探针快照（`ops_probes` / `doc_drift_probe`）。
  - **解决什么痛点**：不强制引入额外语言运行时或常驻后台服务，核心门禁与看板流转纯 CLI 即可完整运行，有图形界面需求时再按需接入。
  - **对应文件/命令**：`kanban_cli`、`ops_probes`、`doc_drift_probe`、`docs/02-layer2-execution-block.md`。
- **`ast-grep`**（推荐）：基于语法树（AST）的代码结构匹配与静态检查工具。
  - **解决什么痛点**：比正则更精准地把 `/correct` 教训固化为代码结构规则，实现 `warning → error` 灰度拦截。
  - **对应文件/命令**：`templates/ast-grep-rule.example.yml`、`bootstrap/Brewfile`。
- **Orca**（可选，统一终端直跑或并行多任务时需要）：原生多 Worktree 与跨端 AI 代理编排运行态；日常直跑（轨道 A）也可统一经 **Orca CLI 终端**发起（零契约零编排），不使用 Orca 时仍可直接在原生客户端使用本体系。
  - **解决什么痛点**：替代自建后台调度守护进程与数据库，开箱提供统一终端入口、Worktree 隔离、子任务派发与状态观测。
  - **对应文件/命令**：`bootstrap/Brewfile`（`stablyai/orca/orca`）、`docs/00-architecture-overview.md`。
- **`aihub`**（可选，多客户端同步时需要）：本体系自研的静态资产同步、体检与派单编译 CLI（命令行界面）。
  - **解决什么痛点**：一份规则/角色/技能真源同步到 Claude Code、Codex、Antigravity、Cursor 四端，避免多端配置漂移。
  - **对应文件/命令**：`aihub sync / doctor / brief / vault`、`docs/01-layer1-asset-block.md`。
- **`launchd`**（可选，macOS 定时巡检时需要）：macOS 原生定时任务调度器。
  - **解决什么痛点**：按需低频拉起确定性运维探针核（`ops_probes` + `doc_drift_probe`，替代已退役 `janitor_agent`）或远期外循环轮询，无需自己写常驻后台服务。
  - **对应文件/命令**：`ops_probes`、`doc_drift_probe`、`docs/05-personal-ai-os-3.0-architecture.md`。
- **`sops + age`**（可选，跨机复刻时需要）：基于现代公钥加密（`age`）的声明式配置文件加密工具（`sops`）。
  - **解决什么痛点**：安全加密并同步本机密钥与账号配置，新电脑一键复刻且 Git 仓库零明文泄露。
  - **对应文件/命令**：`bootstrap/.sops.yaml.template`、`bootstrap/secrets-sync.sh`、`bootstrap/Brewfile`。
- **MCP（模型上下文协议，Model Context Protocol）**（可选）：AI 客户端调用外部工具与数据源的标准接口协议。
  - **解决什么痛点**：配合 `mcp-call` 按需单次拉起低频外部工具（用完即关），避免常驻 MCP 拖慢启动或撑爆上下文。
  - **对应文件/命令**：`mcp-call`、`README.md`（核心 CLI 清单）。
