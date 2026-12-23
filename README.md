# Personal AI OS 3.0 · 4 步研发流水线与独立侧边治理蓝图

> **定位声明**：本仓库是一份**轻量级个人 AI 研发工作区架构蓝图与可复刻模板**（Architecture Blueprint & Starter Templates），**不是**重型 Agent（智能体）替代框架、后台常驻调度平台或容器编排系统。
> **双顶层目标**：**① 减少人类注意力税（Human Attention Tax）** + **② 构建 AI-Native 自循环（Self-Looping System）**。
> 核心理念：**4 步研发流水线（需求入口 → 任务调度 → 研发与质检 → 交付看板与复盘） + `lead`（≤ 1.5 KB）4 类 Agent 读写权限（谁能改什么） + Orca 原生运行态与统一 `~/ws/logs/` + `exit_codes.json` 单一真值源 + 模板 SSOT（`registry.yaml`） + 独立侧边治理包（Sidecar `governance/`）**。微观代码推理 100% 留给原生编码客户端，外层仅做确定性装配、秒级 L0 门禁短路、三道熔断、2 态交付看板（`open`/`resolved` + `hitl`/`sampling` 派生泳道）与 `/correct` 机械硬闭环。

---

## 新读者 3 分钟速通

1. **这套东西解决什么问题**：把日常用 AI 写代码时“频繁盯屏监工、反复返工、同类低级错误一犯再犯”的隐性成本，收口成一套按风险分级放行、自动拦截低级错误、只在关键例外时叫人的 **4 步研发流水线**。
2. **和直接用 Claude Code / Cursor 有啥区别**：它**不替代**任何原生编码客户端，而是套在外层的轻量“安全带 + 质检线”——日常小改动直接对话、零拦截零仪式；只有跨模块并行、独立评审或高危改动时，才切入拆单、秒级门禁、异构只读审查与看板抽查。
3. **最小试用需要装什么**：只需本机已有 **Git + Python 3.11+ + 任意常用 AI 编码客户端**，即可直接拷贝本仓的防误操作门禁与退出码模板试用；进阶再按需加装 `uv`、`ast-grep`、Orca 与可选轻量可视化控制台（完整必装/可选清单见术语表第 5 节）。
4. **第 0 篇必读**：首次打开本仓库，请先花 3 分钟通读 **[docs/GLOSSARY.md（术语速查与前置概念）](docs/GLOSSARY.md)**，用大白话对齐“注意力税、单向门/双向门、L0–L2 门禁、三道熔断、4 类 Agent 读写权限（谁能改什么）”等核心名词，再看下文全景图与 3.0 总案。
5. **零负担可随时回退**：全套设计**无常驻后台守护进程、无数据库**，每条规则与模板都可以按文件逐项拷贝试用，不合用直接 `git revert` 即可无残留退回。

---

## 近期关键变更与升级提示（给复用 / 二次开发者）

> 以下 4 项工程演进已落地验证并同步至 3.0 蓝图与模板；若你正基于本仓库复刻或二次开发，请优先对照升级：

| 演进项 | 旧约定 | 新约定 | 原因与边界 | 对应文档 / 模板 |
| --- | --- | --- | --- | --- |
| **1. Orca AGY 默认顶层主控门禁** | 轨道 A 顶层直跑，Antigravity 角色白名单仅 `advisory`（建议态） | Orca AGY 顶层直发会话默认作 `lead`（`lead_orch`），保留只读查证与普通 Git 命令（保留高危防护），**仅拦文件写入**；仅放行本项目派单目录与经 `transcriptPath` 三要件核实的本会话 `artifactDirectoryPath`（硬保护 `.system_generated` 与 `transcriptPath`（如 `transcript.jsonl`））；经核实的 Subagent（子智能体）与 Orca Worker（工作节点）自动豁免 | 防主控直接下场改码污染上下文，同时不阻日常只读查证；仍属应用层 Hook（钩子）防误护栏，**不等同于 OS（操作系统）沙箱**，Codex 不共用 `git_guard.py`，解释器内联写靠规则/沙箱兜底 | [AGENTS.md.example](templates/AGENTS.md.example) · [05 总案 §3.1/§3.2](docs/05-personal-ai-os-3.0-architecture.md) · [02 执行与门禁 §二/§六](docs/02-layer2-execution-block.md) |
| **2. 统一派单目录收口** | 派单分散在各业务仓 `<repo>/.ai/runs/dispatch/` | 统一收口至 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/<id>.md`；旧目录降为**只读历史归档**，`git_guard.py`（`lead_orch` 权限下）与 `aihub brief --out` 显式拒写旧目录，`receipt_check.py` / `live_report_verify.py` 经 `workspace_lib.py` 单一深模块双兼容读校验，可选轻量可视化控制台通过 CLI + JSON 消费只读快照与窄化 `.md` 预览 | 杜绝多仓分散与 AI 混放，集中防软链、防根平铺、防跨项目与 FIFO（命名管道）阻塞 | [05 总案 §4.5/§4.6](docs/05-personal-ai-os-3.0-architecture.md) · [02 执行与门禁 §二/§三/§五](docs/02-layer2-execution-block.md) · [03 编排 §3.2](docs/03-layer3-chief-of-staff-and-orchestration.md) |
| **3. 项目冷启动上下文防漏链** | 靠人工翻查项目规范，跨目录/跨端启动易漏读项目 `AGENTS.md` 或架构入口 | `ai-context` 自动优先纳入当前仓 `AGENTS.md`（`project-agents`）、`docs/ai-context/README.md`（`project-ai-context`）与 `docs/ai-context/ARCHITECTURE.md`（`project-architecture`）；全局 `AGENTS.md` 强制首轮必读当前仓 `AGENTS.md`/`AGENTS.local.md` 且无 `rg` 实证禁断言“无既有统一入口”；一级 `ARCHITECTURE.md` 直指核心单一真源入口类名与路径 | 根治跨 Worktree/跨端漏读仓红线与重复造轮子，避免核心真源入口只藏在二级 runbook（运行手册）中 | [AGENTS.md.example](templates/AGENTS.md.example) · [05 总案 §4.6](docs/05-personal-ai-os-3.0-architecture.md) · [01 资产块 §五](docs/01-layer1-asset-block.md) · [03 编排 §3.2](docs/03-layer3-chief-of-staff-and-orchestration.md) |
| **4. 防误 Hook 迭代防拖长** | 护栏改造易混同 OS 沙箱目标、陷入偏门 Shell 词法对抗，返修轮反复全量测试 | 动改防误 Hook 前先锁死 Threat Model（威胁模型）边界（不在主线做无限词法军备竞赛）；开发与返修轮仅跑受影响单测，终审再跑全量回归 | 避免安全护栏陷入无限攻防拖慢迭代，守住秒级反馈回路 | [02 执行与门禁 §六](docs/02-layer2-execution-block.md) · [05 总案 §六](docs/05-personal-ai-os-3.0-architecture.md) |

---

## 架构全景图

![Personal AI OS Architecture](diagrams/architecture.svg)

> 3.0 交互式活文档画布见 [diagrams/architecture-workbench.canvas](diagrams/architecture-workbench.canvas)（标准 JSON Canvas 格式，支持 Obsidian 直接打开），新手前置概念见 [docs/GLOSSARY.md](docs/GLOSSARY.md)，完整 3.0 架构总案见 [docs/05-personal-ai-os-3.0-architecture.md](docs/05-personal-ai-os-3.0-architecture.md)。

### 4 步研发流水线一览

| 环节 | 核心定位 | 关键组件与机制 |
| --- | --- | --- |
| **1. 需求入口**（外部 Issue 收件箱） | 按事件调用的多源工单入口（远期 Backlog，无常驻/无 DB） | `IssueEnvelope/v1` + 5 重零信任防线（验签防重放、白名单屏蔽 Bot 自激、幂等去重、`<untrusted_data>` 隔离、服务端查 `workspace.yaml` 定仓定域），改码默认停 `needs_hitl` 审批闸。 |
| **2. 任务调度**（`lead` 拆单派活） | 意图对齐、拆票定级、4 类 Agent 读写权限与风险分门 | `lead`（精简原 `chief-of-staff` 至 ≤ 1.5 KB）+ Orca 原生 Worktree（工作树）隔离 + 同源 9 键 `contract.json` + 模板 SSOT（`registry.yaml`）+ `verify_router.py` 四档路由。 |
| **3. 研发与质检**（编码 + 门禁 + 评审熔断） | 工程重心向验证、环境约束与熔断倾斜（35/65 杠杆比喻） | `coder` / `distiller` + `git_guard.py` → `fix_loop`（L0 秒级零 Token 短路 `2.4s–24s` → L1 异构只读审查 → L2 `governance replay` 三道熔断 + 外部锁存 `ESCALATE`）。 |
| **4. 交付看板与复盘**（看板抽查 + 规则固化 + 巡检） | 减少人工监工与防同类错误复发 | 2 态交付看板（`kanban_cli`：`open`/`resolved` + `hitl`/`sampling` 派生泳道 + `put`/`resolve`/`list`/`show`，需求与执行态由 Git/Orca 只读投影 + 3 行确定性决策头 + 可选轻量可视化控制台）+ `/correct` 五门禁硬闭环（`correct_cli`）+ 主动架构体检（`arch_audit_probe`）+ 12 题回归基准（`bench_runner`）+ 确定性运维探针核（`ops_probes` + `doc_drift_probe`）。 |

---

## 4 类 Agent 读写权限（谁能改什么）与四端诚实矩阵

### 4 类 Agent 读写权限（谁能改什么）

原 `chief-of-staff` 精简为 **`lead`（≤ 1.5 KB）**，全体系收敛为 4 类 Agent 清晰读写权限（环境变量 `AIHUB_WRITE_DOMAIN`）：

| 角色 / Profile | 读写权限边界（`AIHUB_WRITE_DOMAIN`） | 职责与执行边界 |
| --- | --- | --- |
| **`lead`** | `lead_orch`（仅允许写本项目 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/` 与经 `transcriptPath` 三要件核实的本会话 `artifactDirectoryPath`，硬保护 `.system_generated` 与 `transcriptPath`（如 `transcript.jsonl`）并拒写归档只读的 `.ai/runs/dispatch/`；严禁写业务源码/测试或 `llm_wiki/`） | 面向人类对齐意图、收敛计划、稀疏指针派单、读机械门禁与熔断裁决、看板 `triage` 归类与收口。 |
| **`coder`** | `code_repo`（仅业务 Git 仓库，禁写 `~/ws/localStore`） | 按 Red→Green TDD（测试驱动开发）垂直切片实现与定向最小返修，按需通过 `aihub brief --skill` 挂接栈技能。 |
| **`distiller`** | `vault_distill`（仅 `~/ws/localStore`，禁碰业务仓与覆写人类手记） | 多媒介内容拆解与知识沉淀，写前强过 `aihub vault check-write` 门禁。 |
| **`reviewer`** | `read_only`（物理只读） | 唯一研发只读评估基座，按 `verify_router.py` 并行扇出双轴审查、`code-audit`（结合 `dryer` / `crapper` / `mutator` 与 `run_ub_diff`）或 `live-verify-gate`。 |

### 四端真实物理强制力（诚实标注 `enforced | advisory`）

| 客户端 | 强制力 | 安全约束与现实边界 |
| --- | --- | --- |
| **Claude Code** | `enforced` | 顶层 `--agent lead` 生效 `Agent(coder, reviewer, distiller)`（禁嵌套派生），**严禁通配 `Bash(orca *)`**；`reviewer` 禁写工具 + `PreToolUse` `git_guard.py`。 |
| **Codex** | `enforced` | `reviewer` 强锁 `sandbox_mode = "read-only"`；`lead` 保持 `workspace-write` + `git-safety.rules`（不共用 `git_guard.py`；不可设 `read-only`，否则阻断 Orca IPC）。 |
| **Antigravity** | `advisory` | `PreToolUse` 挂载 `git_guard.py`；Orca AGY 顶层直发会话默认启用 `lead_orch` **仅拦文件写入**门禁（不加禁普通 Git，经核实 Subagent / Orca Worker 自动豁免），角色工具白名单仍为建议态且不等同 OS 沙箱，事后须过 `scope_guard.py`。 |
| **Cursor** | `advisory` | 原生无子代理工具白名单且不覆写 `.cursor/hooks.json`（保护 Orca 状态）；**严禁 Cursor 单独承担单向门审批或自审自合**。 |

---

## 3.0 核心 CLI 与工具链

所有门禁与运行态工具统一遵循 `--json` 确定性契约与 `exit_codes.json` 单一真值源；所有本机运行态日志、看板、执行快照与私有凭证统一归口至 **`~/ws/logs/`**（替代历史分散的 `~/ws/scratch/`）：

| 工具 / CLI | 所属环节 | 核心职责 |
| --- | --- | --- |
| **`aihub`** | 2. 任务调度 / 资产 | 多端 Skill / Agent / MCP 同步（含 `enforced \| advisory` 标注）、外部收编（`import`）、健康体检（`doctor`）、索引（`manifest`）、派单编译（`brief --out` 经 `workspace_lib.py` 校验新派单根 `~/.orca/dispatches/` 并显式拒写旧 `.ai/runs/dispatch/`）与知识库写前门禁（`vault`）。 |
| **`ai-context`** | 2. 任务调度 / 资产 | 跨 Worktree 自动溯源主仓，优先自动纳入当前仓 `AGENTS.md`（`project-agents`）、`docs/ai-context/README.md`（`project-ai-context`）与 `docs/ai-context/ARCHITECTURE.md`（`project-architecture`），按目录与任务查询有序、限量冷启动上下文，防跨端漏读规范并替代全盘递归扫描。 |
| **`mcp-call`** / **`ai-html`** / **`ai-memory`** | 2. 任务调度 / 资产 | `mcp-call` 按需单次拉起低频外部 MCP（失效关闭）；`ai-html` 生成只读 HTML 报告；`ai-memory` 在 3.0 降级为 **14 天 TTL（缓存有效期）** L5 轻备忘。 |
| **`fix_loop`** | 3. 研发与质检 / 验证熔断 | 自动化 Review & Fix 状态机：L0 秒级零 Token 短路 → L1 异构审查 → L2 侧边熔断定向返修，外部锁存全部 `ESCALATE` 并双通道落看板。 |
| **`step_manifest`** | 3. 研发与质检 / 证据 | 在 `~/ws/logs/runs/<run_id>/steps/` 生成脱敏不可变步骤快照与 `manifest.json`（含 `sha256` 与阶段耗时），核心 CLI 支持 `--schema` 自发现。 |
| **`governance`** | 独立规则校验包 | 纯 Python 标准库只读侧边治理 CLI（`python3 -m governance replay / diagnose / docs-check / eval`），负责退出码归一化、三道熔断器、五层纠偏与文档防脱节体检。 |
| **`kanban_cli`** | 4. 交付看板与复盘 / 看板 | 2 态深模块交付看板（`~/ws/logs/kanban/cards.jsonl`）：`open` / `resolved` + `hitl`（待拍板）/ `sampling`（待抽检）派生泳道，4 子命令 `put` / `resolve` / `list` / `show`，需求与执行态由 Git/Orca 只读投影呈现，强制 3 行确定性决策头，单向门禁止降级与跳过审批。 |
| **`correct_cli`** | 4. 交付看板与复盘 / 硬闭环 | `/correct` L1–L2 五门禁机械销账（红灯复现 → 单测/`ast-grep` 绿灯 → 合法反例零误报 → 门禁链实测命中 → 独立复核与原子 Commit），禁止仅落 L5 备忘敷衍收口。 |
| **`arch_audit_probe`** | 4. 交付看板与复盘 / 体检 | 按仓 opt-in 的主动架构体检探针（`probes.yaml`），`--first-parent --no-merges` 统计生产源码 churn 与热点文件，单仓去重 + 冷却期 + 无头只读诊断投递 `needs_hitl` 提案。 |
| **`bench_runner`** | 4. 交付看板与复盘 / 回归 | 12 题本机零副作用回归基准（`harness-bench.json`，总耗时 `< 5s`），改核心 Harness/Skill/Prompt 或换模型时按需运行，仅退化时冒泡上看板。 |
| **`ops_probes` + `doc_drift_probe`** | 4. 交付看板与复盘 / 运维与漂移巡检 | 替代已退役的 `janitor_agent`：无 LLM、支持 `--dry-run` 的确定性运维探针核；`ops_probes` 检查脏仓、过期 Worktree、工具链与游标并输出 `~/ws/logs/ops_probes.json`，`doc_drift_probe` 按模板 SSOT（`capabilities/templates/registry.yaml`）校验文档 `template_id` 合法性与未解析 `{{...}}` 占位符。 |
| **轻量可视化控制台（可选）** | 4. 交付看板与复盘 / 观测台 | 原 Go `harness-console` 已退役，改为**通过 CLI + JSON 消费看板（`kanban_cli`）与探针快照（`ops_probes` / `doc_drift_probe`）的轻量可视化控制台（可选接入，非必装）**，默认只读优先，不耦合核心门禁与运行态。 |
| **模板 SSOT（`registry.yaml`）** | 2. 任务调度 / 资产 | 统一登记状态机、架构提案、评审简报与 Agent 回执模板，**禁止 AI 自造回执模板**；脱敏示例见 [agent-receipt.example.md](templates/agent-receipt.example.md) 与 [state-machine.example.md](templates/state-machine.example.md)。 |

---

## 锁死「永不突变重型」的 4 条硬红线

1. **轨道 A 日常直跑、零重型仪式**：常规单会话任务保持原生 Agent 零契约直跑，可统一经 **Orca CLI 终端**发起（零契约零编排；Orca 为可选，也可直接在任意原生客户端对话）；在 Orca AGY 场景下默认启用「顶层主控权限门禁」（可用 `AIHUB_DEFAULT_LEAD_ORCH=0` 显式关闭；保留只读查证与普通 Git 命令、仅拦文件写入并引导委派 Subagent / Worker），仅在跨 Worktree 派单、多模块并行、独立评审或高风险改动时切入 4 步研发流水线自动化流程（轨道 B）。
2. **无常驻守护进程 / 无数据库 + 统一 `~/ws/logs/`**：单机运行态 100% 交由 Orca 原生承载，控制器均为按事件调用的薄 CLI + 本地原子 JSONL，统一落盘 `~/ws/logs/`（`runs/`、`kanban/`、`tmp/`、`secrets/` 700）。
3. **侧边治理零反向依赖 + 原子回退**：`capabilities/` 与 `governance/` 双向零静态 `import`（由 AST 边界单测锁死），可随时黑盒拔除；任何策略/规则升级落在独立原子 Git Commit，回滚即 `git revert`。
4. **安全边界诚实 + 外部副作用永远 HITL（人在回路）**：本地 `git_guard` / `scope_guard` 属于仓级护栏，**不等同于 OS（操作系统）强隔离沙箱**；一切远端推送（`git push`）、远端合入、外部回写、迁移与删功能永远由人类逐项显式审批。

---

## 目录索引

```text
personal-ai-os/
├── README.md                                          # 本文件：Personal AI OS 3.0 全景总览、4 步研发流水线与快速上手
├── LICENSE                                            # MIT License
├── .githooks/
│   └── pre-push                                       # 推送前通用脱敏防呆门禁（支持本机私有黑名单）
├── diagrams/
│   ├── architecture.svg                               # 宽屏矢量架构全景图（深浅色自适应）
│   └── architecture-workbench.canvas                  # 3.0 JSON Canvas 活文档工作台（4 步研发流水线 + 三道熔断 + 2 态看板）
├── docs/                                              # 架构蓝图分册（只读脱敏派生）
│   ├── GLOSSARY.md                                    # 第 0 篇必读 · 一页纸术语速查与前置工具链（新读者首选）
│   ├── 05-personal-ai-os-3.0-architecture.md          # 05 · Personal AI OS 3.0 架构总案与自循环蓝图（架构首选）
│   ├── 00-architecture-overview.md                    # 00 · 2.0 三层核心基线 + 3.0 升级指引
│   ├── 01-layer1-asset-block.md                       # 01 · Layer 1 静态资产块（0 执行态与 exit_codes.json）
│   ├── 02-layer2-execution-block.md                   # 02 · Layer 2 执行宿主、毫秒级无状态门禁与运维核
│   ├── 03-layer3-chief-of-staff-and-orchestration.md  # 03 · Layer 3 总控与动态分批编排（退役状态机）
│   └── 04-sidecar-governance-and-exit-codes.md        # 04 · 独立侧边治理包、三道熔断器、五层纠偏与 docs-check
├── bootstrap/                                         # 跨机声明式复刻脚手架（Homebrew + sops/age）
│   ├── README.md                                      # 新机初始化指南、三步复刻与 5 步验收门禁
│   ├── Brewfile                                       # 精简核心 CLI 与桌面 Cask 清单
│   ├── bootstrap.sh                                   # 声明式、幂等、分步、防覆盖初始化脚本
│   ├── workspace.yaml.template                        # 无硬编码用户名的工作区声明模板
│   ├── secrets-sync.sh                                # 零明文回显的 600 权限密钥同步脚本
│   └── lock.json.example                              # 多仓同步版本锁占位模板
└── templates/                                         # 最小可复制静态样例
    ├── AGENTS.md.example                              # ≤ 2 KB 全局薄路由入口模板
    ├── agent-receipt.example.md                       # 统一 Agent 回执与分支操作简报模板（≤20 行，禁止 AI 自造回执模板）
    ├── state-machine.example.md                       # 状态机文档模板示例（对齐 registry.yaml 与 doc_drift_probe）
    ├── exit_codes.example.json                        # 3.0 统一退出码单一真值源模板（含全量 cli_overrides）
    ├── probes.example.yaml                            # 主动架构体检探针按仓 opt-in 配置模板（纯 stdlib 可解析）
    ├── harness-bench.example.json                     # 12 题本机回归基准套件模板（aios.bench.suite/v1）
    ├── contract.coding.json                           # 同源 9 键编码派单契约模板
    ├── contract.readonly.json                         # 同源 9 键只读评审契约模板
    ├── ast-grep-rule.example.yml                      # warning -> error 灰度规则示例
    └── pre-commit.budget.example                      # 基于 Git index 的规范预算 pre-commit 门禁模板
```

---

## 快速上手路径

### 1. 通读架构蓝图（10 分钟）
- **第 0 篇必读（3 分钟）**：[术语速查与前置概念（GLOSSARY）](docs/GLOSSARY.md)
- **架构总案首选**：[05 · Personal AI OS 3.0 架构总案与自循环蓝图](docs/05-personal-ai-os-3.0-architecture.md)
- **基础分层参考**：
  - [00 · 架构总览（2.0 基线 + 3.0 升级指引）](docs/00-architecture-overview.md)
  - [01 · Layer 1 静态资产块（0 执行态与 `exit_codes.json`）](docs/01-layer1-asset-block.md)
  - [02 · Layer 2 执行宿主与毫秒级无状态门禁](docs/02-layer2-execution-block.md)
  - [03 · Layer 3 总控与动态分批编排](docs/03-layer3-chief-of-staff-and-orchestration.md)
  - [04 · 独立侧边治理包、三道熔断器与五层纠偏](docs/04-sidecar-governance-and-exit-codes.md)

### 2. 启用推送前脱敏防呆门禁
```bash
git config core.hooksPath .githooks
# 可选：在本机创建私有黑名单词表（绝不入 Git），每行一个敏感词
mkdir -p "$HOME/.config/ai-os-export"
```

### 3. 基于模板初始化你的私有工作区
1. 复制并定制 [bootstrap/workspace.yaml.template](bootstrap/workspace.yaml.template) 与 [bootstrap/Brewfile](bootstrap/Brewfile)；
2. 先以零修改预览模式试跑：
   ```bash
   ./bootstrap/bootstrap.sh --help
   ./bootstrap/bootstrap.sh --dry-run --workspace --tools
   ```
3. 创建统一本机运行态目录：`mkdir -p ~/ws/logs/{runs,kanban,tmp,secrets} && chmod 700 ~/ws/logs/secrets`；
4. 将 [templates/AGENTS.md.example](templates/AGENTS.md.example) 精简定制为全局薄路由入口（`≤ 2 KB`），并将主控 `lead` 提示词控制在 `≤ 1.5 KB`；
5. 复制 [templates/exit_codes.example.json](templates/exit_codes.example.json) 作为门禁与侧边 `governance/` 共用的退出码单一真值源；
6. 复制 [templates/probes.example.yaml](templates/probes.example.yaml) 与 [templates/harness-bench.example.json](templates/harness-bench.example.json)，按需启用主动架构体检探针与本机回归基准；
7. 跨边界派单或独立评审时，复制 [templates/contract.coding.json](templates/contract.coding.json) 或 [templates/contract.readonly.json](templates/contract.readonly.json) 作为派单与 `scope_guard` 同源契约，并按模板 SSOT（`registry.yaml`）统一使用 [templates/agent-receipt.example.md](templates/agent-receipt.example.md) 与 [templates/state-machine.example.md](templates/state-machine.example.md)（禁止 AI 自造回执模板，交由 `doc_drift_probe` 校验漂移）；
8. 当同类工程痛点重复出现时，走 `/correct` 五门禁机械闭环，参考 [templates/ast-grep-rule.example.yml](templates/ast-grep-rule.example.yml) 以 `warning -> error` 灰度固化为确定性规则。

---

## License

本项目采用 [MIT License](LICENSE) 开源。
