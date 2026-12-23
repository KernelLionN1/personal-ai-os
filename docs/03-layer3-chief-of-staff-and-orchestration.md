<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 03 · Layer 3 参谋长总控与动态分批编排

> **本册定位**：阐明 Poteto 范式下的 `chief-of-staff`（参谋长）总控角色如何面向人类对齐意图、收敛计划、动态分批派发 Subagent / Orca Worker 并通过 Worktree 隔离推进；同时说明为何正式退役固定流程状态机。
> - 总览入口：[00 · 架构总览](00-architecture-overview.md) · 下一层：[02 · Layer 2 执行与毫秒级无状态门禁](02-layer2-execution-block.md) · 侧边治理：[04 · 独立侧边治理包与统一退出码](04-sidecar-governance-and-exit-codes.md)

---

## 一、为何退役固定流程状态机

早期架构曾引入独立的跨会话固定多票状态机（带 POSIX 文件锁、状态 JSON 持久化、策略哈希与超时抢票围栏）。在真实日常研发中，固定状态机暴露出三类结构性反模式：

1. **状态双源与恢复仪式过重**：真实代码进度已经在 Git 分支、Worktree、PR/Commit 与任务清单中，额外维护一套外部状态机 JSON 必然导致「磁盘状态与 Git 真源漂移」，人工排障成本高于收益。
2. **僵化 DAG 违背软件工程探索本质**：需求拆解、评审返修与突发依赖变更天然是动态的；强行把人机协作塞进预定义状态流转表，反而阻碍参谋长按实测反馈动态调整批次。
3. **Orca 原生能力已覆盖隔离与派发**：Orca 原生提供独立 Worktree 创建、异构 Worker 派发、生命周期感知与结果回传，无需再叠一层自研状态机与锁文件引擎。

**架构裁决**：**彻底退役固定流程状态机**。Layer 3 回归极简：**人类 ↔ `chief-of-staff`（定计划与把关） → 动态分批派发 Subagent / Orca Worker（独立 Worktree 执行） → Layer 2 毫秒级无状态门禁验真**。

---

## 二、Poteto 范式：`chief-of-staff`（参谋长）总控

`chief-of-staff` 是唯一面向人类承担端到端交付协调的主控角色（`capabilities/agents/shared/chief-of-staff.yaml`），核心边界如下：

- **面向人沟通与定计划**：先做意图对齐、需求质疑与风险收敛，形成清晰的分批切片计划；不替人类拍板产品取舍或外部副作用操作。
- **严禁直接写业务源码与测试**：参谋长保持轻量上下文，专注拆解、派单、机械预检与异构交叉派审，绝不亲自下场改业务代码，避免「既当运动员又当裁判」且污染主会话上下文。
- **稀疏指针派单 + 动态分批**：
  - 读/研/查类子任务优先派只读 Subagent 并行收集证据；
  - 写代码/重构/返修任务按模块边界拆成互不冲突的批次，通过 Orca Worker 在独立 Worktree 中并行或分批推进；
  - 每批次收口时先跑 Layer 2 毫秒级无状态门禁（`scope_guard` → `verify_router` → `pre_review_check` → 仓权威测试），再派独立只读 `code-reviewer`（按需挂 `--skill code-audit` 或 `--skill live-verify-gate`）交叉验真，最后用 `receipt_check --fail-on-block` 把关合并放行。

---

## 三、动态双轨与同源 9 键 `contract.json`

### 3.1 动态比例双轨
不设定僵化的 90/10 配额，按任务复杂度动态切换：
- **轨道 A（原生直跑）**：单文件/局部改动、快速修 Bug、查文档、小实验 → 可统一经 **Orca CLI 终端**发起（零契约零编排；Orca 仍为可选），也可直接在原生编码端对话，零契约、零额外仪式。
- **轨道 B（参谋长受控编排）**：跨模块特性、多 Worktree 并行、核心重构、独立评审 → 启用 `chief-of-staff` + 同源 `contract.json` + Orca Worktree 隔离。

### 3.2 同源 9 键 `contract.json` 闭环
跨边界派单与交卷验真强制消费**同一份 `contract.json`**，消除口头派单与手工验收的参数漂移：

```text
contract.json（唯一任务契约 · 严格 9 键白名单）
      │
      ├──[1. 派单编译]──▶ aihub brief --contract <file> --inline-rules [--thin] [--skill <name>]
      │                   • Fail-Closed 校验：拒未知键 / 重复键；写模式拒空/根/../绝对 allowed_paths
      │                   • 模板防重：已确认预加载原生角色定义的命名会话显式加 --thin 省去重复正文
      │                   • 按需叠加 --skill 与 projects/<repo>/agent_overlays/{common.md,<role>.md}
      │
      ├──[2. 动态派发]──▶ chief-of-staff 分批派发 Subagent / Orca Worker（独立 Worktree 隔离）
      │
      └──[3. 交卷验真]──▶ scope_guard.py --repo <wt> --contract <file> --json
                          → verify_router.py → pre_review_check.py → 仓权威测试
                          → 独立 code-reviewer 评审 → receipt_check.py --fail-on-block
```

- **合法 9 键白名单**（`aihub_core/agents.py:ALLOWED_CONTRACT_KEYS`）：
  `schema_version`、`task_id`、`base_commit`、`role`、`task`、`objective`、`readonly`、`allowed_paths`、`checks`。
- **多 Agent 极简 Handoff 与模板 SSOT 协议**：跨阶段交接（规划 → 编码 → 评审）与 Agent 交卷严禁倾倒原始对话历史或**由 AI 自造回执模板**；统一按 `capabilities/templates/registry.yaml` 选路（≤20 行极简回执、状态机等文档规范），并由 `doc_drift_probe` 校验 `template_id` 与占位符漂移。
- **静态样例**：[contract.coding.json](../templates/contract.coding.json) · [contract.readonly.json](../templates/contract.readonly.json) · [agent-receipt.example.md](../templates/agent-receipt.example.md) · [state-machine.example.md](../templates/state-machine.example.md)。
- **统一派单目录收口（3.0 演进）**：派单文件统一落盘至 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/<id>.md`（`aihub brief --out` 与 `git_guard.py`（`lead_orch` 权限下）均经 `workspace_lib.py` 校验并显式拒写旧目录）；历史上分散在各业务仓的 `<repo>/.ai/runs/dispatch/` 仅作**只读历史归档**保留，由 `receipt_check.py` / `live_report_verify.py` 只读兼容验真。另在 3.0 架构中，`chief-of-staff` 已精简收敛为 `lead`（Orca AGY 顶层直发会话默认作 `lead` 仅拦文件写入，详见 [05 · Personal AI OS 3.0 架构总案](05-personal-ai-os-3.0-architecture.md)）。
- **项目冷启动上下文防漏链**：派单与方案调研前，`ai-context` 自动优先收录当前仓 `AGENTS.md`（`project-agents`）、`docs/ai-context/README.md`（`project-ai-context`）与 `docs/ai-context/ARCHITECTURE.md`（`project-architecture`），并配合全局 `AGENTS.md`（[AGENTS.md.example](../templates/AGENTS.md.example)）的「首轮必读当前仓 `AGENTS.md`/`AGENTS.local.md` + 对 `src/` 做 `rg` 实证」硬规；建议在项目一级 `ARCHITECTURE.md` 直接点名核心单一真源入口（如鉴权/认人/配置中心的类名与文件路径），避免只藏在二级 runbook（运行手册）中。

---

## 四、多 Agent 参谋长协同矩阵（当前参考基线，按需扩展）

> 说明：以下角色并非架构硬性定数，而是当前编码与知识场景下的最小参考基线；以 `chief-of-staff` 为唯一总控入口，下方专职 Agent 池随业务域动态增减。

| 角色 | 写权限 | 调度层级 | 典型协同方式 |
| --- | --- | --- | --- |
| **`chief-of-staff`** | 仅规划/派单，禁改业务码 | Layer 3 主控 | 面向人类定计划，动态分批派发并收口放行 |
| **`coder`** | 受 `allowed_paths` 约束写业务码 | Layer 2 写叶子 | 在独立 Worktree 中 Red→Green TDD 落地并自测 |
| **`code-reviewer`** | 严格只读（`AIHUB_READONLY=1`） | Layer 2 读叶子 | 双轴评审；按需挂 `code-audit`（含 `ub-mode` 三 CLI：`dryer`/`crapper`/`mutator` + `run_ub_diff.py`）/ `live-verify-gate` |
| **`content-distiller`** | 受 `vault check-write` 约束 | Layer 2 内容叶子 | 多媒介拆解，沉淀至 `dailyStore/` 或经门禁入 `llm_wiki/` |

> 注：早期 `janitor_agent` 已退役，原定时运维与文档巡检收敛为 Layer 2 确定性无 LLM 探针核（`ops_probes` + `doc_drift_probe`），对业务仓严格只读。

---

## 五、轻量演进闭环（重复痛点 → 确定性规则）

不建自动改码引擎；当同类工程痛点真实重复 **`≥ 2` 次**（或由侧边 `governance/` 输出 `PROPOSE_OPTIMIZATION`），按 3 步收口：

1. **隔离验证（Explore）**：在 `~/ws/scratch/explore/<topic>/` 用真实正例（必检出）与合法易混负例（零误报）验证最小规则或工具；失败直接清理 `scratch`。
2. **优先下沉确定性工具（Crystallize）**：
   - 静态问题 → 写 1 条 `ast-grep` YAML 规则（参考 [ast-grep-rule.example.yml](../templates/ast-grep-rule.example.yml)），先设 `severity: warning` 灰度观测，零误报后再改 `severity: error` 转正；
   - 长期经验 → 经 `ai-memory` 候选审查，由人类确认后晋升至规则或 `llm_wiki/`。
3. **单次独立 Git 提交（HITL）**：人类审阅 `git diff` 并手跑单测后以独立原子提交入库，随时可单点 `git revert`。
