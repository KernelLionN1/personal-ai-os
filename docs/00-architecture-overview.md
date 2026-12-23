<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 00 · 架构总览（2.0 三层轻量核心基线 + 3.0 升级指引）

> **3.0 升级指引**：Personal AI OS 已演进至 **3.0（4 步研发流水线与自循环架构）**——引入双顶层目标（减少人类注意力税 + AI-Native 自循环）、`lead`（≤ 1.5 KB）4 类 Agent 读写权限（谁能改什么）、四端 `enforced | advisory` 诚实矩阵、统一 `~/ws/logs/` 运行态、`fix_loop` + `governance replay` 三道熔断、4 列交付看板、模板 SSOT（`registry.yaml`）与 `/correct` 五门禁硬闭环。**新读者建议先看 [术语速查与前置概念（GLOSSARY）](GLOSSARY.md)，完整 3.0 总案请直接阅读 [05 · Personal AI OS 3.0 架构总案与自循环蓝图](05-personal-ai-os-3.0-architecture.md)**；本册保留为 2.0 三层核心与侧边治理 SPI 的基础分层参考。

> **本册定位**：Personal AI OS 2.0 的三层轻量核心边界契约与红线基线。实时版本锁统一查阅 `~/ws/env/bootstrap/lock.json`，实时技能/工具清单统一查阅 `~/ws/env/MANIFEST.md`，运行期只读状态由 CLI + JSON 探针快照（`ops_probes` / `doc_drift_probe` / `kanban_cli`）产出并可按需接入轻量可视化控制台（可选，非必装；原 Go `harness-console` 已退役）；本册**不写死动态提交 SHA 与 Skill 总数**。
> - 交互画布：[architecture-workbench.canvas](../diagrams/architecture-workbench.canvas) · 快速上手入口：[README](../README.md)

---

## 一、三层核心单向依赖 + 独立侧边治理 SPI 边界

架构由**三层轻量核心**与**一个可随时黑盒拔除的独立侧边治理包（`governance/`）**构成：

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ Layer 3 · 参谋长总控层（Chief-of-Staff & Dynamic Orchestration）              │
│  chief-of-staff（Poteto 范式）：面向人类对齐意图、收敛计划、动态分批派发      │
│  通过 Subagent / Orca Worker + Worktree 隔离推进；已退役固定流程状态机       │
└───────────────────────────────────────┬──────────────────────────────────────┘
                                        │  单向契约派发与门禁验真（不接管微观推理）
                                        ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ Layer 2 · 执行与毫秒级无状态门禁（Execution & Stateless Gates）               │
│  原生宿主（Codex / Claude Code / Cursor / Antigravity）+ Orca 原生运行态     │
│  事前：git_guard.py（全局唯一真源，Fail-Closed）                             │
│  事后：scope_guard / verify_router / receipt_check / with_live_service       │
│  确定性运维探针：ops_probes + doc_drift_probe · 可选 CLI+JSON 轻量控制台     │
└───────────────────────────────────────┬──────────────────────────────────────┘
                                        │  仅通过确定性 CLI (--json) 单向消费
                                        │  （AST 单测 test_layer_boundary 锁死 0 反向依赖）
                                        ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ Layer 1 · 静态资产块（Static Asset Block · 0 执行态）                         │
│  capabilities/{skills,rules,agents,mcp,templates,scripts} · exit_codes.json  │
│  Three-Zone Vault（dailyStore / glossary / llm_wiki）                        │
│  对外 CLI：aihub · ai-context · ai-memory · mcp-call · ai-html               │
└───────────────────────────────────────┬──────────────────────────────────────┘
                                        │
        ════════════════════════════════╪═══════════════════════════════
        侧边解耦边界（capabilities/scripts/ 严禁 import governance）
        ════════════════════════════════╪═══════════════════════════════
                                        ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ Sidecar · 独立侧边治理包（~/ws/env/governance/ · 纯标准库 · 只读默认）        │
│  单向消费：Layer 2 JSONL 事实事件流 + Layer 1 exit_codes.json（只读）         │
│  版本化 SPI：FactEvent → VerifierAdapter → NormalizedVerdict                 │
│             → Optimizer（三道熔断器）→ GovernanceAdvice + 五层纠偏分流       │
│  防脱节体检：python3 -m governance docs-check                                │
└──────────────────────────────────────────────────────────────────────────────┘
```

- **核心本质**：**轻量 Harness（运行约束壳） = 静态资产确定性引用层 + 毫秒级无状态薄门禁 + 可拔除侧边治理**。不做重型 Agent 替代框架，不建后台常驻调度守护进程或数据库。
- **分册导航**：
  - [05 · Personal AI OS 3.0 架构总案与自循环蓝图（推荐优先阅读）](05-personal-ai-os-3.0-architecture.md)
  - [01 · Layer 1 静态资产块](01-layer1-asset-block.md)
  - [02 · Layer 2 执行宿主与毫秒级无状态门禁](02-layer2-execution-block.md)
  - [03 · Layer 3 参谋长总控与动态分批编排](03-layer3-chief-of-staff-and-orchestration.md)
  - [04 · 独立侧边治理包与统一退出码](04-sidecar-governance-and-exit-codes.md)

---

## 二、Orca 原生运行态与统一 `exit_codes.json`

### 2.1 Orca 原生运行态（退役固定流程状态机）
- 历史上的固定多票状态机带来了额外的锁文件维护、状态漂移与恢复仪式。随着 Orca 原生提供 Worktree 隔离、Worker 派发、状态观测与跨端协作，**编排运行态全面收敛至 Orca 原生能力 + `chief-of-staff` 动态分批派发**。
- 业务进度与交付边界直接由 Git Worktree、同源 9 键 `contract.json` 与仓库内轻量文档承载，不再维护独立的外部状态机引擎。

### 2.2 统一 `exit_codes.json` 单一真值源
- 所有自研门禁脚本的退出码语义统一定义在 `~/ws/env/capabilities/scripts/exit_codes.json`（模板见 [templates/exit_codes.example.json](../templates/exit_codes.example.json)）：
  - `0`（`PASS`）：通过放行；
  - `1`（`FIXABLE`）：可修复失败（测试、烟测或回执门禁未过）；
  - `2`（`FATAL`）：硬策略违规、写门禁拒绝、配置/参数错误或服务启动失败；
  - `3`（`DEGRADED`）：子系统降级（如检索后端缺失，在治理层映射为非自动重试）；
  - `4`（`FATAL`）：路由、配置或仓库前置条件错误（部分 CLI 如 `verify_router` 可通过 `cli_overrides` 声明为 `NEED_COMMIT` / `FIXABLE`）；
  - `10`（`PREFLIGHT`）：环境、凭证、端口绑定或外部副作用前置阻塞（触发人工裁决）。
- Layer 2 门禁按此约定退出，独立侧边 `governance/` 只读消费同一份 JSON（缺失时静默降级至内置映射），彻底消除退出码多处硬编码漂移。

---

## 三、动态比例双轨与「确定性 CLI vs LLM 语义判断」切分

### 3.1 动态比例双轨（不写死僵化比例）
任务按风险面、跨边界程度与并发需求**动态选择轨道**，而非套用固定百分比配额：

| 执行轨道 | 触发特征 | 执行路径 | 仪式成本 |
| --- | --- | --- | --- |
| **轨道 A · 原生直跑** | 单会话、局部改动、日常修 Bug、快速问答与资料调研 | 可统一经 **Orca CLI 终端**发起（零契约零编排；Orca 仍为可选），也可直接在 Codex / Claude Code / Cursor / Antigravity 对话；依靠薄 `AGENTS.md`、按需 `ai-context --json` 与事前 `git_guard.py` | 零外部编译器、零契约 JSON、零中间状态文件 |
| **轨道 B · 参谋长受控编排** | 跨模块/多文件协作、独立只读评审、高风险架构重构、多 Worktree 并行 | `chief-of-staff` 对齐计划 → 同源 9 键 `contract.json` + `aihub brief` → 动态分批派 Subagent / Orca Worker → 毫秒级无状态门禁链（`scope_guard` / `verify_router` / `receipt_check`）→ 按需交侧边 `governance/` 诊断 | 确定性命令可复现、每步有机器回执 |

### 3.2 「确定性 CLI」vs「LLM 语义判断」切分

| 能力域 | 归属机制 | 工程理由 |
| --- | --- | --- |
| 角色门禁、规则装配与冷启动上下文 | **100% CLI 确定性** | `aihub brief --inline-rules` 与 `ai-context --json` 消除模型漏读规范与全盘递归扫描。 |
| 静态规则、越界核查、变更面路由与回执验真 | **100% CLI 确定性** | `scope_guard`、`verify_router`、`receipt_check`、`with_live_service` 与 `aihub vault check-write` 机械裁决，不信模型自述。 |
| 失败归因、熔断与五层纠偏分流 | **100% CLI 确定性（侧边）** | `governance/` 基于 `FactEvent` 与 `exit_codes.json` 确定性判定 `PROCEED / ADVISE_RETRY / ESCALATE / PROPOSE_OPTIMIZATION`。 |
| 需求质疑、模块边界设计与 Red→Green TDD | **保留 LLM 语义判断** | 模糊意图消歧、深模块抽象与异常边界设计不可硬编码替代。 |
| 深层代码评审与反例猎手 | **CLI 窄化 + LLM 终判** | 3 秒机械预检先行收窄噪声，独立只读 `code-reviewer` 做语义与架构终判。 |

---

## 四、物理目录蓝图（分区 A–E）与跨仓防脑裂

采用「**分区 A–E**」描述物理磁盘拓扑，与逻辑分层 `Layer 1–3 + Sidecar` 解耦，遵循四条原则：**可复刻资产与瞬态产物分离、团队正式需求入业务 Git、重型原物料与纯文本笔记分离、敏感凭据独立隔离**。

```text
~/ws/
├── env/                                       # 【分区 A】Home Repo（$AI_WORKSPACE · 全部受控复刻）
│   ├── capabilities/                          #   [Git A] Layer 1 静态真源 + Layer 2 无状态门禁脚本 + 单测
│   │   └── scripts/
│   │       ├── 资产侧：aihub / aihub_core / context_loader / mcp-call / memory_review / exit_codes.json
│   │       └── 执行侧：hooks/git_guard / verify_router / receipt_check / with_live_service / ops_probes / doc_drift_probe
│   ├── governance/                            #   [Git E] 独立侧边只读治理包（SPI / 熔断器 / docs-check）
│   ├── projects/                              #   [Git D] 项目级共享资产唯一真源（跨 Worktree 共享）
│   │   ├── _shared/                           #     跨项目导航与共享索引（原 Go harness-console 已退役）
│   │   └── <repo>/                            #     context / factory (scope_guard, pre_review_check, ctrim) / summaries
│   ├── upstream/cli/                          #   第三方源码 CLI，经 wrapper 暴露至 ~/.local/bin/
│   ├── bootstrap/                             #   [Git C] Brewfile + bootstrap.sh + lock.json + secrets/*.enc.json
│   ├── workspace.yaml                         #   本机模板渲染生成（无硬编码用户名）
│   └── MANIFEST.md                            #   aihub manifest 原子生成（实时真源索引，不手改）
│
├── project/<repo>/                            # 【分区 B】业务工程仓（团队协作真源）
│   ├── docs/{requirements,specs,ai-context}/  #   [入业务 Git] 正式需求、ADR 与仓库红线
│   └── .ai/{work,runs}/                       #   [业务仓 .gitignore] 在途工作包与运行证据（不跨机复刻）
│
├── localStore/                                # 【分区 C1】Three-Zone Vault（Obsidian 知识大仓库）
│   ├── dailyStore/                            #   人类主写区（防 Agent 静默覆写）
│   ├── glossary/                              #   人机共维护轻量术语表
│   └── llm_wiki/                              #   [Git B] Agent 主写、人类只读长期知识库（写前过 vault check-write）
├── media/{books,videos,audio,papers}/         # 【分区 C2】重型原物料（PDF/视频/音频，不进 Vault 与 Git）
│
├── scratch/{temp,explore,handoff,logs}/       # 【分区 D1】全局瞬态与探索沙箱（随时可 rm -rf，含 hook_audit.jsonl）
├── AI/orca/                                   # 【分区 D2】Orca 托管活跃 Worktree（用完即删，新机零复刻）
└── secrets/{accounts,certs}/                  # 【分区 E】本机高敏私有状态（0700/0600，绝不入普通 Git）
```

### 跨仓唯一性裁决（防脑裂）
- **Factory 路径**：唯一裁决者为 `workspace_lib.resolve_project_factory_dir`；若业务仓残留旧 `.ai/factory`，直接报 `SPLIT_BRAIN_DETECTED` 非零退出。
- **Git 防护 Hook**：唯一真源为 `capabilities/scripts/hooks/git_guard.py`，严禁在业务仓或工厂目录保留重复副本。
- **侧边治理隔离**：AST 边界测试强制保证 `capabilities/scripts/` 零 `import governance`，确保侧边包可随时独立升级或移除。

---

## 五、安全边界诚实声明

> **本地仓级门禁 ≠ OS（操作系统）强隔离沙箱**

- `git_guard.py`、`scope_guard.py`、`receipt_check.py` 与侧边 `governance/` 属于**本地仓级防误操作、事后审计与只读熔断护栏**，其机械约束范围限于单仓库 Git 工作树、涉改符号链接与受管子进程。
- 上述工具**无法隔离**仓外任意路径读写、本机环境变量/敏感凭证读取或外网访问请求。
- 在具备并验证独立 OS / VM（虚拟机）强隔离前，**严禁无人值守自动修改业务仓或自动合入主干**；任何涉及外部副作用（发消息、写远端、改线上配置、跨仓推送）的操作永远走 HITL 人工裁决。

---

## 六、后续升级触发条件（缺实测证据一律不做）

| 被延后 / 砍除的增强项 | 明确升级触发条件（缺证据一律不动） |
| --- | --- |
| **常驻后台调度守护进程 / SQLite 队列** | Orca 原生 Worktree 与参谋长动态分批连续 2 周出现无法靠人工确认解决的并发争抢。 |
| **OS 强隔离沙箱（`Lima` + `gVisor` / VM）** | 需无人值守执行陌生外部仓库/不可信脚本，或实测出现原生宿主沙箱越权逃逸。 |
| **A2A 网络桥接或外部调度 API** | 出现 Orca 与本地 CLI 均无法满足的独立外部消费者需要调用本机能力。 |
| **侧边 `governance/` 接入 LLM Optimizer** | 规则版三道熔断器与五层纠偏分流无法覆盖高频复杂故障，且已有完整脱敏回放集验证收益。 |
