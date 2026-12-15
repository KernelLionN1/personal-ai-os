# Personal AI OS 3.0 · 4 步研发流水线与独立侧边治理蓝图

> **定位声明**：本仓库是一份**轻量级个人 AI 研发工作区架构蓝图与可复刻模板**（Architecture Blueprint & Starter Templates），**不是**重型 Agent（智能体）替代框架、后台常驻调度平台或容器编排系统。
> **双顶层目标**：**① 减少人类注意力税（Human Attention Tax）** + **② 构建 AI-Native 自循环（Self-Looping System）**。
> 核心理念：**4 步研发流水线（需求入口 → 任务调度 → 研发与质检 → 交付看板与复盘） + `lead`（≤ 1.5 KB）四角色写域分权 + Orca 原生运行态与统一 `~/ws/logs/` + `exit_codes.json` 单一真值源 + 独立侧边治理包（Sidecar `governance/`）**。微观代码推理 100% 留给原生编码客户端，外层仅做确定性装配、秒级 L0 门禁短路、三道熔断、4 列看板抽查与 `/correct` 机械硬闭环。

---

## 新读者 3 分钟速通

1. **这套东西解决什么问题**：把日常用 AI 写代码时“频繁盯屏监工、反复返工、同类低级错误一犯再犯”的隐性成本，收口成一套按风险分级放行、自动拦截低级错误、只在关键例外时叫人的 **4 步研发流水线**。
2. **和直接用 Claude Code / Cursor 有啥区别**：它**不替代**任何原生编码客户端，而是套在外层的轻量“安全带 + 质检线”——日常小改动直接对话、零拦截零仪式；只有跨模块并行、独立评审或高危改动时，才切入拆单、秒级门禁、异构只读审查与看板抽查。
3. **最小试用需要装什么**：只需本机已有 **Git + Python 3.11+ + 任意常用 AI 编码客户端**，即可直接拷贝本仓的防误操作门禁与退出码模板试用；进阶再按需加装 `uv`、`ast-grep`、Orca 与 Go 看板（完整必装/可选清单见术语表第 5 节）。
4. **第 0 篇必读**：首次打开本仓库，请先花 3 分钟通读 **[docs/GLOSSARY.md（术语速查与前置概念）](docs/GLOSSARY.md)**，用大白话对齐“注意力税、单向门/双向门、L0–L2 门禁、三道熔断、写域分权”等核心名词，再看下文全景图与 3.0 总案。
5. **零负担可随时回退**：全套设计**无常驻后台守护进程、无数据库**，每条规则与模板都可以按文件逐项拷贝试用，不合用直接 `git revert` 即可无残留退回。

---

## 架构全景图

![Personal AI OS Architecture](diagrams/architecture.svg)

> 3.0 交互式活文档画布见 [diagrams/architecture-workbench.canvas](diagrams/architecture-workbench.canvas)（标准 JSON Canvas 格式，支持 Obsidian 直接打开），新手前置概念见 [docs/GLOSSARY.md](docs/GLOSSARY.md)，完整 3.0 架构总案见 [docs/05-personal-ai-os-3.0-architecture.md](docs/05-personal-ai-os-3.0-architecture.md)。

### 4 步研发流水线一览

| 环节 | 核心定位 | 关键组件与机制 |
| --- | --- | --- |
| **1. 需求入口**（外部 Issue 收件箱） | 按事件调用的多源工单入口（远期 Backlog，无常驻/无 DB） | `IssueEnvelope/v1` + 5 重零信任防线（验签防重放、白名单屏蔽 Bot 自激、幂等去重、`<untrusted_data>` 隔离、服务端查 `workspace.yaml` 定仓定域），改码默认停 `needs_hitl` 审批闸。 |
| **2. 任务调度**（`lead` 拆单派活） | 意图对齐、拆票定级、写域分权与风险分门 | `lead`（精简原 `chief-of-staff` 至 ≤ 1.5 KB）+ Orca 原生 Worktree（工作树）隔离 + 同源 9 键 `contract.json` + `verify_router.py` 四档路由。 |
| **3. 研发与质检**（编码 + 门禁 + 评审熔断） | 工程重心向验证、环境约束与熔断倾斜（35/65 杠杆比喻） | `coder` / `distiller` + `git_guard.py` → `fix_loop`（L0 秒级零 Token 短路 `2.4s–24s` → L1 异构只读审查 → L2 `governance replay` 三道熔断 + 外部锁存 `ESCALATE`）。 |
| **4. 交付看板与复盘**（看板抽查 + 规则固化 + 巡检） | 减少人工监工与防同类错误复发 | 4 列交付看板（`kanban_cli` + 3 行确定性决策头 + `harness-console` 受控本地拍板）+ `/correct` 五门禁硬闭环（`correct_cli`）+ 主动架构体检（`arch_audit_probe`）+ 12 题回归基准（`bench_runner`）+ 确定性运维核（`ops_probes`）。 |

---

## 四角色写域分权与四端诚实矩阵

### 四角色写域分权

原 `chief-of-staff` 精简为 **`lead`（≤ 1.5 KB）**，全体系收敛为四角色清晰写域（`AIHUB_WRITE_DOMAIN`）：

| 角色 / Profile | 写域边界 | 职责与执行边界 |
| --- | --- | --- |
| **`lead`** | `lead_orch`（严禁写业务源码/测试或 `llm_wiki/`） | 面向人类对齐意图、收敛计划、稀疏指针派单、读机械门禁与熔断裁决、看板 `triage` 归类与收口。 |
| **`coder`** | `code_repo`（仅业务 Git 仓库，禁写 `~/ws/localStore`） | 按 Red→Green TDD（测试驱动开发）垂直切片实现与定向最小返修，按需通过 `aihub brief --skill` 挂接栈技能。 |
| **`distiller`** | `vault_distill`（仅 `~/ws/localStore`，禁碰业务仓与覆写人类手记） | 多媒介内容拆解与知识沉淀，写前强过 `aihub vault check-write` 门禁。 |
| **`reviewer`** | `read_only`（物理只读） | 唯一研发只读评估基座，按 `verify_router.py` 并行扇出双轴审查、`code-audit`（结合 `dryer` / `crapper` / `mutator` 与 `run_ub_diff`）或 `live-verify-gate`。 |

### 四端真实物理强制力（诚实标注 `enforced | advisory`）

| 客户端 | 强制力 | 安全约束与现实边界 |
| --- | --- | --- |
| **Claude Code** | `enforced` | 顶层 `--agent lead` 生效 `Agent(coder, reviewer, distiller)`（禁嵌套派生），**严禁通配 `Bash(orca *)`**；`reviewer` 禁写工具 + `PreToolUse` `git_guard.py`。 |
| **Codex** | `enforced` | `reviewer` 强锁 `sandbox_mode = "read-only"`；`lead` 保持 `workspace-write` + `git-safety.rules`（不可设 `read-only`，否则阻断 Orca IPC）。 |
| **Antigravity** | `advisory` | `git_guard.py` 挂 `PreToolUse`，角色工具白名单为建议态，事后须过 `scope_guard.py`。 |
| **Cursor** | `advisory` | 原生无子代理工具白名单且不覆写 `.cursor/hooks.json`（保护 Orca 状态）；**严禁 Cursor 单独承担单向门审批或自审自合**。 |

---

## 3.0 核心 CLI 与工具链

所有门禁与运行态工具统一遵循 `--json` 确定性契约与 `exit_codes.json` 单一真值源；所有本机运行态日志、看板、执行快照与私有凭证统一归口至 **`~/ws/logs/`**（替代历史分散的 `~/ws/scratch/`）：

| 工具 / CLI | 所属环节 | 核心职责 |
| --- | --- | --- |
| **`aihub`** | 2. 任务调度 / 资产 | 多端 Skill / Agent / MCP 同步（含 `enforced \| advisory` 标注）、外部收编（`import`）、健康体检（`doctor`）、索引（`manifest`）、派单编译（`brief`）与知识库写前门禁（`vault`）。 |
| **`ai-context`** | 2. 任务调度 / 资产 | 跨 Worktree 自动溯源主仓，按目录与任务查询有序、限量冷启动上下文，替代全盘递归扫描。 |
| **`mcp-call`** / **`ai-html`** / **`ai-memory`** | 2. 任务调度 / 资产 | `mcp-call` 按需单次拉起低频外部 MCP（失效关闭）；`ai-html` 生成只读 HTML 报告；`ai-memory` 在 3.0 降级为 **14 天 TTL（缓存有效期）** L5 轻备忘。 |
| **`fix_loop`** | 3. 研发与质检 / 验证熔断 | 自动化 Review & Fix 状态机：L0 秒级零 Token 短路 → L1 异构审查 → L2 侧边熔断定向返修，外部锁存全部 `ESCALATE` 并双通道落看板。 |
| **`step_manifest`** | 3. 研发与质检 / 证据 | 在 `~/ws/logs/runs/<run_id>/steps/` 生成脱敏不可变步骤快照与 `manifest.json`（含 `sha256` 与阶段耗时），核心 CLI 支持 `--schema` 自发现。 |
| **`governance`** | 独立规则校验包 | 纯 Python 标准库只读侧边治理 CLI（`python3 -m governance replay / diagnose / docs-check / eval`），负责退出码归一化、三道熔断器、五层纠偏与文档防脱节体检。 |
| **`kanban_cli`** | 4. 交付看板与复盘 / 看板 | 4 列交付看板（`~/ws/logs/kanban/cards.jsonl`）：`submit` / `triage` / `sync-runs` / `sample` / `approve` / `decide` / `batch-archive`，强制 3 行确定性决策头，单向门禁止降级与跳过审批。 |
| **`correct_cli`** | 4. 交付看板与复盘 / 硬闭环 | `/correct` L1–L2 五门禁机械销账（红灯复现 → 单测/`ast-grep` 绿灯 → 合法反例零误报 → 门禁链实测命中 → 独立复核与原子 Commit），禁止仅落 L5 备忘敷衍收口。 |
| **`arch_audit_probe`** | 4. 交付看板与复盘 / 体检 | 按仓 opt-in 的主动架构体检探针（`probes.yaml`），`--first-parent --no-merges` 统计生产源码 churn 与热点文件，单仓去重 + 冷却期 + 无头只读诊断投递 `needs_hitl` 提案。 |
| **`bench_runner`** | 4. 交付看板与复盘 / 回归 | 12 题本机零副作用回归基准（`harness-bench.json`，总耗时 `< 5s`），改核心 Harness/Skill/Prompt 或换模型时按需运行，仅退化时冒泡上看板。 |
| **`ops_probes`** | 4. 交付看板与复盘 / 运维 | 从原 `janitor` 抽离的确定性运维探针核（无 LLM、支持 `--dry-run`），检查脏仓、过期 Worktree、工具链与游标，输出 `~/ws/logs/ops_probes.json`。 |
| **`harness-console`** | 4. 交付看板与复盘 / 观测台 | 本机只读优先工作台（`127.0.0.1:8787`），提供 4 列交付看板、受控本地拍板（`-enable-kanban-actions` + 随机 CSRF Token）、注意力税与四项反向护栏、资产盘点（30d 降级 / 90d 退役）与最近会话轻索引。 |

---

## 锁死「永不突变重型」的 4 条硬红线

1. **轨道 A 日常直跑、零拦截**：常规单会话任务保持原生 Agent 直跑，零契约、零中间文件；仅在跨 Worktree 派单、多模块并行、独立评审或高风险改动时切入 4 步研发流水线自动化流程（轨道 B）。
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
│   └── architecture-workbench.canvas                  # 3.0 JSON Canvas 活文档工作台（4 步研发流水线 + 三道熔断 + 4 列看板）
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
7. 跨边界派单或独立评审时，复制 [templates/contract.coding.json](templates/contract.coding.json) 或 [templates/contract.readonly.json](templates/contract.readonly.json) 作为派单与 `scope_guard` 同源契约；
8. 当同类工程痛点重复出现时，走 `/correct` 五门禁机械闭环，参考 [templates/ast-grep-rule.example.yml](templates/ast-grep-rule.example.yml) 以 `warning -> error` 灰度固化为确定性规则。

---

## License

本项目采用 [MIT License](LICENSE) 开源。
