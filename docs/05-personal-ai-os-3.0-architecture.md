<!-- Read-only sanitized public export derived from the Personal AI OS 3.0 architecture baseline. -->

# 05 · Personal AI OS 3.0 架构总案与自循环蓝图

> **本册定位**：Personal AI OS 3.0 的公开架构总案与演进路线图，承接并升级 [00 · 架构总览（2.0 三层轻量核心基线）](00-architecture-overview.md)；首次阅读建议先看 [术语速查与前置概念（GLOSSARY）](GLOSSARY.md)。
> - 交互式画布：[architecture-workbench.canvas](../diagrams/architecture-workbench.canvas) · 全景总览：[README](../README.md)
> - 配套静态模板：[exit_codes.example.json](../templates/exit_codes.example.json) · [agent-receipt.example.md](../templates/agent-receipt.example.md) · [state-machine.example.md](../templates/state-machine.example.md) · [probes.example.yaml](../templates/probes.example.yaml) · [harness-bench.example.json](../templates/harness-bench.example.json)

---

## 一、核心定调与 2.0 → 3.0 本质代差

### 1.1 双顶层目标与四条防“假省事”硬防线

Personal AI OS 3.0 将一切架构决策收敛至**双核心最高目标**：

1. **减少人类注意力税（Human Attention Tax）**：绝不把多窗口监工、频繁手工确认、翻日志拼上下文转嫁给人类，一切朝“让人更省事且不降质量”演进；
2. **AI-Native 自循环（Self-Looping System）**：围绕「实现 → 秒级 L0 短路 → 异构审查 → 三道熔断返修 → `/correct` 沉淀 L1/L2 护栏 → 主动架构体检」构建内生正反馈闭环，让系统越跑越稳、越跑越少打断人。

为防止“假省事、真翻车”，系统在机制层锁死**四条硬防线**：

1. **静默自愈、只冒泡例外（缺证即停 + 外部锁存所有 `ESCALATE`）**：`fix_loop` 执行 `L0 → 返修 → 异构评审 GO → 落看板` 全程零打断人类；必跑门禁缺工具或超时一律 Fail-Closed（失效关闭）停机，外层控制器锁存所有 `ESCALATE`，绝不允许后续 `PASS` 洗白历史硬熔断。
2. **「10 秒拍板」确定性决策头**：进入「需拍板 · HITL（人在回路）」的看板卡片强制携带 3 行决策头（推荐动作 / 风险一句话 / 门禁与核心 diff 结论），**必须由绑定具体 Commit SHA 与证据哈希的机器产物确定性生成**，禁止模型自由编造。
3. **单向门逐项授权 + 双向门受控批量归档**：严禁降级 `door_tier`（风险门类）、严禁对 `needs_hitl` 卡片直接 `sample` 销账（单向门必须显式 `approve` 逐项授权）；批量归档命令仅允许处理「已冻结且逐项核验的双向门样本」，混合批次原子拒绝。
4. **全量注意力度量 + 四项反向护栏**：按原始任务全量统计「实际打断次数 + 人工耗时」，并绑定**漏审率、回退率（`revert`）、积压量、抽检覆盖率**四项反向护栏，防止 Goodhart 定律（为刷低打断率而放松把关）。

- **速度发力点**：在大规模单测耗时长达数分钟的现实约束下，10x–100x 提速聚焦于将**「首次失败反馈延迟（Time-to-First-Failure）」压至 `2.4s–24s`**——通过秒级 L0 静态与受影响单测短路，绝不等待全套测试或浪费评审模型 Token。
- **工程重心比喻（35% 实现 / 65% 验证、环境约束与熔断）**：35/65 是工程杠杆配比的形象比喻，并非机械固定比例。核心是将精力从脆弱的文本回执正则、重型派单模板与无人消费的周报中抽离，投向**环境强约束、确定性门禁、异构 `Verifier（验证智能体）` 与三道熔断**。

### 1.2 保留四条防重型硬红线

1. **轨道 A 日常直跑**：普通单会话任务零契约、零中间文件，可统一经 **Orca CLI 终端**发起（零契约零编排；Orca 仍为可选，也可直接在原生编码端对话）；仅跨 `Worktree（工作树）` 派单、多模块并行、独立评审或外循环入队时切入自动化主流程（轨道 B）。
2. **无常驻守护进程 / 无数据库 + 统一 `~/ws/logs/` 运行态**：单机运行态 100% 交由 Orca 原生承载，新增运行态控制器均为**按事件调用的薄 CLI（命令行界面）**与本地原子 JSONL（按行分隔的 JSON）文件。所有本机运行态日志（`hook_audit.jsonl`、`fact_events.jsonl`、`ops_probes.json`）、交付看板（`~/ws/logs/kanban/cards.jsonl`）、执行切片归档（`~/ws/logs/runs/`）、临时目录（`~/ws/logs/tmp/`）与私有凭证（`~/ws/logs/secrets/`，`chmod 700`）统一归口至 `~/ws/logs/`，取代历史分散的 `~/ws/scratch/`。
3. **侧边治理零反向依赖**：`~/ws/env/governance/` 保持纯 Python 3.11+ 标准库，`capabilities/` 与 `governance/` 双向零静态 `import`，由 `AST（抽象语法树）` 边界单测静态锁死。
4. **外部副作用永远 HITL**：任何远端推送（`git push`）、远端合入、外部评论/消息回写、生产配置变更或数据库迁移，均须人类显式确认后执行。

### 1.3 2.0 → 3.0 本质代差

- **从「LLM 写格式化文本回执 + 正则猜对错」→「门禁直出结构化 `FactEvent（事实事件）`」**。
- **从「侧边 `governance/` 孤立空转」→「同轮聚合决定性事件驱动三道熔断与外部锁存」**。
- **从「教训写入 `memory.jsonl` 沉睡 / 周报无人勾选」→「`/correct` L1–L2（回归单测 / 静态规则）五门禁机械硬闭环」**。
- **从「人工监控多窗口与肉眼翻 diff」→「2 态交付看板 + 3 行确定性决策头 + 分层抽样 + 主动架构体检探针」**。

---

## 二、Personal AI OS 3.0 4 步研发流水线全景架构

```text
================================================================================
1. 需求入口 · 外部 Issue 收件箱 (External Issue Ingress SPI)  [按事件调用，无常驻/无DB]
  GitHub Issue · Linear · Slack · 飞书 Bot · 钉钉机器人 · Discord  (远期 Backlog)
    └─ 5重零信任防线: 验签防重放 → 发送者白名单(屏蔽Bot自激) → 幂等去重 → <untrusted_data>隔离 → 服务端定仓定域
    ▼  IssueEnvelope/v1 (JSON)
================================================================================
2. 任务调度 · lead 拆单派活与策略路由  [Lead / Orca / 权限与分门策略]
  lead (≤1.5KB · Claude 禁通配 orca* | Codex workspace-write 保 Orca IPC)
  Orca 原生隔离 Worktree · 4 类 Agent 读写权限 (lead_orch | code_repo | vault_distill | read_only)
    ▼  contract.json (9键) + 模板 SSOT (registry.yaml) + verify_router.py (4档路由)
================================================================================
3. 研发与质检 · 编码 + 门禁 + 评审熔断  [重心倾斜验证与熔断]
  [实现层] Bounded coder / distiller Worktree + git_guard (权限隔离 + 高危命令拦截)
      ▼
  [验证与熔断层 · fix_loop]
    L0 秒级零 Token 短路 (2.4s–24s): scope_guard → pre_review_check (ast-grep+dryer) → ctrim → affected_tests
       └─ 任意失败直接聚合 1 条决定性 FactEvent 跳裁决（省 100% Reviewer Token）
    L1 异构并行审查 (仅 L0 全绿进入): Standard reviewer + [命中路由] with_live_service / run_ub_diff / code-audit
       ▼  保留全量原始证据 + 同轮聚合 1 条决定性 FactEvent/v1 + step_manifest 快照 (sha256)
    L2 侧边三道熔断裁决: `python3 -m governance replay` (解析 JSON action，外锁全部 ESCALATE)
       ├─ PROCEED ──────────────► 双向门本地可逆合并(+分层抽样) / 单向门 100% HITL 审批
       ├─ ADVISE_RETRY ─────────► 定向最小违规 Brief 返修 (≤2次最小修复，第2轮收窄 allowed_paths)
       ├─ ESCALATE ─────────────► 立即冻结 Worktree + 复盘包 + 人工接管 (同签名连败 / A→B→A 震荡 / 副作用)
       └─ PROPOSE_OPTIMIZATION ─► 自动触发「4. 交付看板与复盘」的 `/correct` L1–L2 固化微票
================================================================================
4. 交付看板与复盘 · 看板抽查 + 规则固化 + 巡检  [Hardening, Kanban & Ops]
  `/correct` (`correct_cli`) L1–L2 五门禁微票 (回归单测 / ast-grep warning→error / git_guard / exit_codes)
  2 态交付看板 (`kanban_cli`: `open`/`resolved` + `hitl`/`sampling` 派生泳道 + 可选轻量可视化控制台，经 CLI + JSON 消费快照)
  主动架构体检探针 (`arch_audit_probe`) · 12 题回归基准 (`bench_runner`) · 确定性运维探针核 (`ops_probes` + `doc_drift_probe`)
  [退场/降级] 原 Go `harness-console` 与 `janitor_agent` 退役 · 禁止 AI 自造回执模板 · `ai-memory` 降为 14 天 TTL (缓存有效期) L5 备忘
================================================================================
```

---

## 三、4 类 Agent 读写权限（谁能改什么）与四端诚实安全边界矩阵

### 3.1 4 类 Agent 读写权限（谁能改什么）

| 角色 / Profile | 读写权限边界（`AIHUB_WRITE_DOMAIN`） | 核心职责 |
| --- | --- | --- |
| **`lead`**（精简原 `chief-of-staff`） | `lead_orch`（仅放行本项目 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/` 与经 `transcriptPath` 三要件核实的本会话 `artifactDirectoryPath`，硬保护 `.system_generated` 与 `transcriptPath`（如 `transcript.jsonl`）并显式拒写归档只读的 `.ai/runs/dispatch/`；严禁写业务 `src/`/`tests/` 或 `llm_wiki/`） | 意图对齐、拆票、稀疏指针派单、读机械门禁与熔断裁决、看板 `triage` 与收口；系统提示词压至 `≤ 1.5 KB`，移除冗余流程正文。 |
| **`coder`** | `code_repo`（仅业务 Git 仓库，禁写 `~/ws/localStore`） | `Vertical Slice TDD（垂直切片测试驱动开发）` 实现与定向最小返修。 |
| **`distiller`**（保留独立 Profile） | `vault_distill`（仅 `~/ws/localStore`，禁碰业务代码仓与覆写人类手记） | 多媒介内容拆解与知识沉淀，写前强过 `aihub vault check-write`。 |
| **`reviewer`**（原 `code-reviewer`） | `read_only`（物理只读） | 唯一研发只读评估基座，按 `verify_router.py` 并行扇出双轴审查、`code-audit` 或 `live-verify-gate`。 |

### 3.2 四端真实强制力矩阵（诚实标注 `enforced | advisory`）

配置同步工具（`aihub sync`）在各客户端显式标注真实物理强制力，杜绝“纸面安全”：

| 宿主客户端 | 真实强制力 | 关键配置与安全约束 |
| --- | --- | --- |
| **Claude Code** | `enforced` | 顶层 `--agent lead` 仅允许派发 `Agent(coder, reviewer, distiller)`（子代理不可嵌套派生），**严禁通配 `Bash(orca *)`**；`reviewer` 配置 `disallowedTools: Write,Edit,MultiEdit,NotebookEdit` + `PreToolUse` `git_guard.py`。 |
| **Codex** | `enforced` | `reviewer` 强锁 `sandbox_mode = "read-only"`；`lead` **严禁设 `read-only`**（会阻断 Orca IPC 报 `runtime_access_denied`），保持 `workspace-write` + `git-safety.rules`（不共用 `git_guard.py`）。 |
| **Antigravity** | `advisory` | `PreToolUse` 挂载 `git_guard.py`；在 Orca AGY 运行态下对顶层用户直发会话默认启用 `lead_orch` 权限门禁（**仅拦文件写入**，经核实 Subagent / Orca Worker 自动豁免），角色工具白名单仍为建议态，事后必须通过 `scope_guard.py` 机械核查。 |
| **Cursor** | `advisory` | 原生无子代理工具白名单，且不覆写 `.cursor/hooks.json`（保护 Orca 状态）；**严禁 Cursor 单独承担单向门审批或自审自合**。 |

**Orca AGY 默认顶层主控权限门禁与诚实边界**：

- **仅拦文件写入、保留只读查证**：Orca AGY 用户直发顶层会话默认视作 `lead`（`lead_orch`），保留只读工具查证与普通 Git 命令（仍保留高危 Git 拦截），**仅拦截文件写入**，引导源码、测试、文档与知识库写入交由 Subagent（子智能体）或 Orca Dispatched Worker（受派工作节点）执行；
- **严格核实的双写白名单 + 信任锚点硬保护**：`lead_orch` 仅放行本项目统一派单目录 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/` 与经 `transcriptPath` 三要件（`artifactDirectoryPath` 末段匹配 `conversationId`、路径无软链且其内存在真实常规 `transcriptPath` 文件）Fail-Closed 核实的本会话 `artifactDirectoryPath`，并对 `.system_generated` 与 `transcriptPath`（如 `transcript.jsonl` 及其父级，兼容 APFS 大小写不敏感）施加硬保护，防止会话自我篡改豁免凭据；
- **受派会话自动豁免**：经核实的 AGY Subagent 与 Orca Dispatched Worker 自动豁免默认 `lead_orch` 权限拦截，按受派角色权限执行；
- **诚实安全边界**：该机制属于**应用层 Hook（钩子）防误护栏**，**不等同于 OS（操作系统）沙箱**；Codex 端不共用 `git_guard.py`（依赖自身 `sandbox_mode` 与 `git-safety.rules`）；解释器内联写（如 `python -c` / `node -e`）依赖项目规则与原生沙箱兜底，不在 Hook 主线陷入词法对抗。

---

## 四、核心自动化引擎与 3.0 工具链契约

### 4.1 自动化 Review & Fix 状态机（`fix_loop` + `governance replay`）

- **退出码与重放语义对齐**：
  1. `exit_codes.json`（模板见 [templates/exit_codes.example.json](../templates/exit_codes.example.json)）补全 `run_ub_diff`（`3 -> FINDINGS/FIXABLE`、`5 -> ISOLATION_FAILED/PREFLIGHT`）、`pre_review_check`、`scope_guard`、`ctrim`、`doctor`、`affected_tests` 的 `cli_overrides`；未知退出码与负信号（如 `-9`）一律归类 `FATAL`。
  2. `governance` CLI 诊断成功恒退出 `0`，控制面**必须解析 JSON 输出的 `action` 字段**，不以退出码替代裁决。
  3. 控制面保留全量原始证据，但同轮聚合 1 条决定性 `FactEvent/v1` 经 `python3 -m governance replay` 重放，按 `(run_id, task_id)` 隔离并由外层控制器锁存所有 `ESCALATE`。
- **防死循环与防 Token 爆炸 4 锁**：
  1. **L0 零 Token 短路**：静态门禁与受影响单测未全绿，绝不拉起任何 `reviewer` LLM。
  2. **重试与震荡熔断**：`MAX_RETRIES = 3`（至多 2 次定向最小修复）；命中 `FATAL` / `PREFLIGHT` / 外部副作用零重试直报 `ESCALATE`；连续同签名失败或 **A→B→A 震荡**立即 `ESCALATE`。
  3. **最小违规上下文**：返修仅传 `minimal_fix_brief` + 失败 `file:line` + 失败命令，严禁传入全量历史对话。
  4. **可写路径收敛锁**：第 2 轮返修自动收紧 `contract.json` 的 `allowed_paths` 至本次违规文件及对应测试。
- **单向门 vs 双向门分级放行**：
  - **双向门**：纯本地可单次 `git revert`、未命中数据库迁移/Hook/高危路径、L0 全绿 + 异构非 Cursor `reviewer` 给出 `GO` → 允许本地可逆合并并进入分层抽样池（常规 **10%**、返修过 **30%**、Cursor 执行 **50%**）。
  - **单向门**：一切远端 `git push`/外部回写/发消息、数据库迁移、Hook 改动、静态规则升格 `error`、删功能或模糊外部工单 → **100% HITL 逐项人工审批**。

### 4.2 2 态交付看板、3 行确定性决策头与可选轻量可视化控制台（`kanban_cli`）

- **2 态深模块 + 2 派生泳道**：看板收敛为 **2 态（`open` / `resolved`）+ 2 派生泳道（`hitl` 待拍板 / `sampling` 待抽检）**，需求与执行态由 Git / Orca 只读投影呈现；数据以轻量 `KanbanCard/v1` 原子追加至 `~/ws/logs/kanban/cards.jsonl`（正文与完整日志通过指针指向 `~/ws/logs/runs/<run_id>/`）。
- **4 子命令极简接口**：统一收口为 **`put` / `resolve` / `list` / `show`**（`fix_loop` 确定性调用 `kanban_cli put` 落卡，无需依赖客户端脆弱的 `Stop` Hook；日常审批、抽检与查询均经 `resolve` / `list` / `show` 幂等完成）。
- **3 行确定性决策头**：所有 `hitl`（待拍板）卡片强制绑定具体 Commit SHA 与证据哈希，由机器产物直接生成「推荐动作 / 风险一句话 / 门禁与核心 diff 结论」，杜绝模型幻觉摘要。
- **可选轻量可视化控制台（原 Go `harness-console` 已退役）**：日常拍板与抽检 100% 可通过 `kanban_cli put / resolve / list / show` 独立完成；如需可视化界面，可按需接入**通过 CLI + JSON 消费看板与探针快照的轻量可视化控制台（可选接入，非必装）**，保持默认只读优先，并可一键复制带上下文开聊与原子 `git revert` 命令。

### 4.3 `/correct` L1–L2 五项机械销账门禁（`correct_cli`）

- **触发源**：`PROPOSE_OPTIMIZATION`、`ESCALATE`、`code-audit` 高危反例或跨轮重复错误签名，幂等生成 `CorrectCandidate/v1` 微票，**严禁仅落 L5 `memory.jsonl` 敷衍收口**。
- **五项机械销账门禁**（缺一不可）：
  1. **旧错红灯复现**：构造最小复现用例确认门禁/测试在修复前稳定失败；
  2. **L1/L2 修复绿灯**：沉淀为 L1 回归单测或 L2 `ast-grep` 规则（首版 `warning` 灰度）并验证通过；
  3. **合法反例零误报**：提供合法代码样本验证新规则无误报；
  4. **实际门禁链实测命中**：在真实门禁命令链中验证可被触发拦截；
  5. **独立复核 + 独立原子 Commit**：经只读 `reviewer` 复核并落在独立原子 Git 提交，可单次 `git revert`。
- `ast-grep` 规则连续 10 轮零误报后提示升格 `error`；`ai-memory` 降级为 14 天 TTL（缓存有效期）的轻量备忘。

### 4.4 主动架构体检探针（`arch_audit_probe` + `probes.yaml`）

- **按仓 Opt-in（显式启用）**：通过纯 stdlib 可解析的 `probes.yaml`（模板见 [templates/probes.example.yaml](../templates/probes.example.yaml)）声明目标仓库、固定集成基准 ref（如 `origin/dev` 或 `main`）、生产源码前缀与排除/测试模式。
- **精确生产 Churn 统计**：强制使用 `git log --first-parent --no-merges` 仅统计生产源码净增行与单文件热点 churn（自动剔除测试、文档、lockfile 与构建产物）。
- **低噪投递闭环**：满足触发阈值（提交数 / 净增行 / 热点文件 churn / 最大间隔天数）时，经**单仓单在途去重 + 冷却期 + 无头只读诊断 + 两阶段游标推进**，向看板 `needs_hitl` 投递一份只读架构体检摘要提案，**绝不自动拆票或改码**。

### 4.5 脱敏快照清单、12 题本机回归基准与资产盘点

- **脱敏不可变快照清单（`step_manifest`）**：每次运行在 `~/ws/logs/runs/<run_id>/steps/<NN>-<step>/` 留存脱敏输入/输出快照、`manifest.json`（含 `sha256` 校验和与端到端阶段耗时），核心 CLI 支持 `--schema` 自发现。
- **12 题本机回归基准（`bench_runner` + `harness-bench.json`）**：沉淀真实反例为确定性、零副作用、总耗时 `< 5s` 的本机回归探测集（模板见 [templates/harness-bench.example.json](../templates/harness-bench.example.json)），在修改核心 Harness/Skill/Prompt 或切换主力模型时按需运行；通过则静默留档，**仅测出质量退化或耗时异常上涨时**投递 `needs_hitl` 卡片上看板。
- **确定性运维探针核（`ops_probes` + `doc_drift_probe`）**：替代已退役的 `janitor_agent`，收敛为无 LLM、支持 `--dry-run` 的纯脚本核——`ops_probes` 检查脏仓、过期 Worktree、工具链版本与游标健康并输出 `~/ws/logs/ops_probes.json`；`doc_drift_probe` 依据模板 SSOT（`capabilities/templates/registry.yaml`，**禁止 AI 自造回执模板**）自动巡检 `template_id` 合法性与未解析 `{{...}}` 占位符。
- **资产生命周期盘点与可选轻量可视化控制台**：
  - 资产按「常用（30d ≥ 3）/ 偶用（1–2）/ 闲置（0）」盘点，执行 **Skill / 低频 MCP / 高频复用 Prompt 30 天未用降级、90 天未用退役归档至 `archive/`**（Agent 保持 `≤ 5` 扁平常驻）。
  - 原 Go `harness-console` 已退役，改为**通过 CLI + JSON 消费看板与探针快照的轻量可视化控制台（可选接入，非必装）**，可按需只读展示 7–14 天活跃会话元数据与 `~/.orca/dispatches/` 窄化 `.md` 预览（仅放行常规 3 层 `<project>/<topic>/<file>.md`，拒绝软链、隐藏路径与目录穿越）。

### 4.6 统一派单目录收口与项目冷启动防漏链

- **统一派单目录（`~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/<id>.md`）**：
  - 正式替代历史上分散在各业务仓的 `<repo>/.ai/runs/dispatch/`，后者保留为**只读历史归档**；
  - **写入口硬拒旧**：`git_guard.py`（`lead_orch` 权限下）与 `aihub brief --out` 统一调用 `workspace_lib.py` 单一深模块校验落入新派单根的路径并**显式拒写旧目录**（`code_repo` 权限未加此拦截），同步拦截软链、项目根平铺、跨项目越界与 `..` 目录穿越，杜绝 AI 混放；
  - **读校验双兼容**：`receipt_check.py` 与 `live_report_verify.py` 通过 `workspace_lib.py` 同时支持新根校验与历史 `<repo>/.ai/runs/dispatch/` 只读兼容，并以非阻塞常规文件校验防止 FIFO（命名管道）读卡死。
- **项目冷启动上下文防漏链（`ai-context` + 全局 `AGENTS.md` + 一级 `ARCHITECTURE.md`）**：
  - `ai-context`（`context_loader.py`）跨 Worktree 自动溯源主仓后，优先自动将当前仓根目录 `AGENTS.md`（`project-agents`）、`docs/ai-context/README.md`（`project-ai-context`）与 `docs/ai-context/ARCHITECTURE.md`（`project-architecture`）纳入受限输出，解决跨目录/跨端启动漏读项目规范的问题；
  - 全局薄入口 `AGENTS.md`（模板见 [templates/AGENTS.md.example](../templates/AGENTS.md.example)）明确硬规：**首轮必读当前仓 `AGENTS.md` 与 `AGENTS.local.md`（若存在）；方案/调研前须读项目架构索引并对 `src/` 做 `rg` 实证，未举证检索前严禁断言“无既有统一入口”**；
  - **面向二次开发者的最佳实践**：项目一级 `ARCHITECTURE.md` 应直接点名核心单一真源入口（如鉴权/认人/配置中心的关键类名与文件路径），避免只藏在二级 runbook（运行手册）中导致冷启动漏查与重复造轮子。

---

## 五、分阶段演进路线与远期 Backlog

| 阶段 | 核心交付 | 验收与收敛标准 |
| --- | --- | --- |
| **Phase 1 · 夯基** | 清理安全债与硬编码环境依赖；统一 `exit_codes.json` 与 `FactEvent/v1`；落实 4 类 Agent 读写权限与四端诚实矩阵；打通 `governance replay` 同轮聚合与 `ops_probes` + `doc_drift_probe` 确定性运维探针核。 | AST 双向零 `import` 锁死；未知码与硬熔断 100% 锁存；CLI + JSON 稳定输出 `FactEvent` 与运维探针快照（供可选轻量控制台消费）。 |
| **Phase 2A · 内循环与看板减税** | 串联 `fix_loop` 影子闭环（L0 秒级短路 → L1 异构审查 → L2 熔断返修 → `kanban_cli` 双通道建卡）；落地 3 行确定性决策头、注意力税与四项反向护栏、双向门受控批量归档；上线 `arch_audit_probe` 只读提案探针。 | 首次失败反馈 `2.4s–24s`；零串票、零错放、单向门不可降级；混合批次批量归档原子拒绝。 |
| **Phase 2B · 硬闭环与回归基准** | 上线 `correct_cli` 五门禁机械销账闭环；影子双跑零漂移后放开双向门本地可逆合并并削减旧文本正则；上线受控本地拍板、资产盘点与最近会话索引；落地 `step_manifest` 与 `bench_runner` 12 题本机回归基准。 | 高频人工打断可沉降为 L1/L2 护栏；12 题基准 `< 5s` 全绿且零副作用。 |
| **Phase 3 · 公开仓同步** | 同步脱敏架构总案、3.0 交互画布与静态模板至公开蓝图仓。 | 全量脱敏扫描与 `.githooks/pre-push` 零命中通过。 |

### 远期 Backlog（下一周期按需评估，默认不引入）

1. **外循环多源巡检与 Ingress SPI（`IssueEnvelope/v1`）**：
   - 覆盖 **GitHub / Linear / Slack / 飞书 / 钉钉 / Discord**，坚持 **Pull/Push 同构、无常驻无 DB**（单机默认 `launchd` 定时薄 CLI + `flock` 原子写 + 两阶段高水位游标，Webhook Push 仅作可选入口）。
   - 统一 Adapter SPI（`verify_signature` / `parse_event` / `poll_since` / `route_hint` / `reply_status`）叠加 **5 重零信任防线**：① 平台原生验签 + 防重放 + `0600` 发送者白名单（硬屏蔽自身 `bot_id` 防自激）；② 版本化 `idempotency_key` 幂等去重 + 单源速率熔断；③ 外部正文独立落盘并以 `<untrusted_data>` 隔离，禁拼入契约路径；④ **服务端查 `workspace.yaml` 确定性定仓定域**，外部文本零权限指定 repo/path；⑤ 写代码类外部工单恒落看板 `needs_hitl`（`door_tier=one_way` / `AWAITING_INGRESS_APPROVAL`），须人类审批后才可入轨道 B，一切外部回写恒为 HITL。
2. **OS / 容器级强隔离沙箱（按需启用）**：本机可信仓阶段维持轻量隔离（Orca Worktree + `git_guard.py` + Codex `read-only`）；仅当进入外部不可信代码执行、自动安装第三方依赖或外部 Issue 自动改码阶段时，再引入 macOS `sandbox-exec` 或轻量容器沙箱。

---

## 六、跨阶段工程约定

- **单实现 + 异构审查 vs 并行竞稿（≥ 3 份）**：
  - 常规功能与验证逻辑只写**一份实现**，通过异构只读 `reviewer` 把关，严禁多 Agent 并行写同一文件制造合并冲突；
  - **替换旧核心门禁/裁决引擎或方案分叉难以定案时**，显式启动**并行竞稿（至少 3 份，由不同子窗口或不同模型对照产出）**，横向对比方案或做新旧影子双跑（Shadow Replay）定案后，再收敛为单份正式实现。
- **Agent UI/HTML 自检约定**：前端页面、HTML 报告与可视化产出物一律遵循「代码/API 生成 + 最终视觉验收通过内置浏览器打开 → 读 DOM/交互点击 → 截图自检」，不依赖脆弱的多鼠标 GUI 模拟。
- **防误 Hook 迭代防拖长约定**：对 `git_guard.py` 等应用层防误 Hook 做增改前，须先锁死 Threat Model（威胁模型）边界（不与 OS 沙箱混淆、不在主线陷入偏门 Shell 词法对抗军备竞赛）；开发与评审返修轮仅跑受影响单测，终审收口再跑全量测试，避免拉长反馈回路。
