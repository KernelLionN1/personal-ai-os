<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 02 · Layer 2 执行与毫秒级无状态门禁

> **本册定位**：定义微观编码执行宿主、Orca 原生运行态、事前/事后毫秒级无状态确定性门禁链、确定性运维探针核（`ops_probes` + `doc_drift_probe`）与可选轻量可视化控制台（原 Go `harness-console` 与 `janitor_agent` 已退役）。实时多仓状态与版本锁以探针 JSON 快照和 `~/ws/env/bootstrap/lock.json` 为准。
> - 总览入口：[00 · 架构总览](00-architecture-overview.md) · 上一层：[03 · Layer 3 参谋长总控与动态分批编排](03-layer3-chief-of-staff-and-orchestration.md) · 下一层：[01 · Layer 1 静态资产块](01-layer1-asset-block.md) · 侧边治理：[04 · 独立侧边治理包与统一退出码](04-sidecar-governance-and-exit-codes.md)

---

## 一、原生宿主 + Orca 原生运行态（微观推理 100% 放手）

- **四大原生编码宿主**：Codex、Claude Code、Cursor、Antigravity 各自原生负责代码理解、Red→Green TDD（测试驱动开发）循环与上下文压缩；Harness 绝不接管或转译客户端内部推理。
- **Orca 原生运行态**：作为唯一异构 Worker 编排与多 Worktree 隔离宿主（同机与配对远程 `--on` 通用），提供原生的 Worktree 生命周期、终端管理、任务派发与结果回收，**不再自建第二套无头调度器或外部固定状态机**。
- **外部宿主原生 Skill 隔离与 Cursor Hook 保护**：
  - 宿主内置 Skill 通过 `ai-hub.yaml` 的 `external_managed_skills` 白名单声明外部所有权，避免 `aihub doctor` / `aihub import` 误抢管；
  - `aihub sync` 与本机脚本**严禁覆写 `~/.cursor/hooks.json`**，保护 Orca 内置状态感知通道。

---

## 二、事前毫秒级无状态护栏：`git_guard.py`

- **全局唯一真源**：`~/ws/env/capabilities/scripts/hooks/git_guard.py`（严禁在业务仓或工厂目录保留重复副本）。
- **多端挂载**：统一挂入 Antigravity `hooks.json` 与 Claude Code `settings.json`（带存在性兜底），Codex 独立软链 `git-safety.rules`（**不共用 `git_guard.py`**）。
- **无状态 `Fail-Closed` 拦截**：
  - 拦截危险 Git 写操作（强制推送、破坏性重置等）与业务仓残留 `.ai/factory` 脑裂；
  - **Orca AGY 默认顶层主控权限门禁（仅拦文件写入）**：在 Orca AGY 运行态下，顶层用户直发会话默认套用 `lead_orch` 权限（可用 `AIHUB_DEFAULT_LEAD_ORCH=0` 显式关闭），保留只读查证与普通 Git 命令（仍保留高危 Git 拦截），**仅拦截文件写入**；仅放行本项目统一派单目录 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/` 与经 `transcriptPath` 三要件（末段匹配 `conversationId`、无软链且含真实常规 `transcriptPath`）核实的本会话 `artifactDirectoryPath`；对 `.system_generated` 与 `transcriptPath`（如 `transcript.jsonl` 及其父级）施加硬保护防自篡改；经核实的 AGY Subagent（子智能体）与 Orca Dispatched Worker（受派工作节点）自动豁免默认权限拦截；
  - **统一派单目录拒旧（`lead_orch` 权限）**：在 `lead_orch` 权限下复用 `workspace_lib.py` 单一深模块校验写入路径，显式拒写已归档只读的 `<repo>/.ai/runs/dispatch/`（与 `aihub brief --out` 拒旧规则一致；`code_repo` 权限未加此拦截），同时拦截软链、项目根平铺、跨项目越界与 `..` 目录穿越；
  - 遇到损坏 JSON、畸形未闭合引号或解析异常一律拒绝放行；
  - 注入 `AIHUB_READONLY=1` 进入只读评审模式时，拦截一切变更工作树的 Git 命令；若脱敏审计日志（`~/ws/logs/hook_audit.jsonl`）写入失败亦直接 `deny`，绝不静默降级放行。

---

## 三、事后毫秒级无状态门禁链

Worker 交卷仅代表执行结束，**不等于验收通过**。所有跨边界改动按需通过以下**无状态、确定性、遵守 `exit_codes.json`** 的机器门禁（单步独立可重跑，不维护跨会话状态机）：

| 门禁工具 | 归属位置 | 核心职责与裁决机制 |
| --- | --- | --- |
| **`scope_guard.py`** | `projects/<repo>/factory/tools/` | 直读与派单同源的 9 键 `contract.json`（`base_commit` / `allowed_paths` / `readonly`），核查单仓三源 diff、全部未跟踪文件与涉改路径符号链接逃逸；`readonly: true` 时任何 1 字节改动即阻断。 |
| **`verify_router.py`** | `capabilities/scripts/` | 读取 `projects/<repo>/factory/verify_routes.json`，基于 NUL 分隔 `git diff --name-status -z`（重命名同时评估源与目标）确定性路由至 `docs_only / standard / live / ub / live+ub`，并解析动态模型槽位；工作树未提交且要求 `--require-clean` 时返回 `exit 4`（`NEED_COMMIT`）。 |
| **`receipt_check.py`** | `capabilities/scripts/` | 收口 `coder` 与唯一研发只读角色 `code-reviewer`（3.0 收敛为 `reviewer`）的交卷回执验真，严格对齐模板 SSOT（`capabilities/templates/registry.yaml`，**禁止 AI 自造回执模板**，示例见 [agent-receipt.example.md](../templates/agent-receipt.example.md)）；支持 `--expect-audit` 与 `--expect-live`（绑定主控持有的实机报告 `run_id`、`head_sha`、`smoke_cmd` 与 `cleanup_verified`）；与 `live_report_verify.py` 共用 `workspace_lib.py` 单一深模块校验派单简报路径，同时支持新根 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/` 与历史 `<repo>/.ai/runs/dispatch/` 只读兼容（防软链、防根平铺、防跨项目与 FIFO（命名管道）阻塞）；`NO_GO`、`CONDITIONAL_GO` 与 `FINDINGS` 统一置 `blocks_merge=true`（`--fail-on-block` 退出码 `2`）。 |
| **`with_live_service.py`** | `capabilities/scripts/` | 托管无 Mock 实机验真：按动态空闲回环端口拉起本地服务，执行无重定向健康探针与实例身份核验、`0700/0600` `O_NOFOLLOW` 脱敏日志与全进程组（PGID）回收校验；依赖/凭证缺失或外部副作用时以 **`exit 10`（`PREFLIGHT`）** 输出结构化 `[LiveVerifyRequest]` 交由人类拍板，绝不假绿。 |
| **`run_ub_diff.py` + `ub-mode` 三 CLI** | `capabilities/scripts/` + `upstream/cli/` | 挂载至 `code-reviewer --skill code-audit` 按需深度体检：`dryer`（增量查重）、`crapper`（高复杂度低覆盖热点）、`mutator`（隔离变异测试），配合 `run_ub_diff.py` 在干净 detached worktree / `/tmp` 隔离执行，绝不原地污染工作树，不接入默认自动门禁。 |
| **`pre_review_check.py`** + 仓权威门禁 | `projects/<repo>/factory/tools/` + 业务仓自带 | 3 秒机械预检（`ast-grep` 规则 `warning/error` + 查重）叠加目标业务仓权威测试门禁（验证 `HEAD` 匹配、工作树干净与受影响测试全过）。 |

> **与侧边治理对接**：上述门禁每次运行可单向追加结构化 JSONL 事实事件（`FactEvent`）至运行日志，供侧边 `governance/` 只读诊断与熔断分析，门禁本身保持 0 治理状态、0 `import governance`。

---

## 四、确定性运维探针核：`ops_probes` + `doc_drift_probe`

- **架构演进**：原低频后台打杂 `janitor_agent`（含定时 LLM 周报）已正式退役，全面收敛为**无 LLM（大语言模型）、确定性、支持 `--dry-run` 的纯脚本运维探针核**（可由 `launchd` 等系统定时任务按需触发）：
  - **`ops_probes`**：检查多仓脏工作树、过期 Worktree、工具链版本与游标健康，结果以脱敏 JSON 写入 `~/ws/logs/ops_probes.json`；
  - **`doc_drift_probe`**：依据模板 SSOT（`capabilities/templates/registry.yaml`）自动巡检正式文档的 `template_id` 合法性、版本对齐与未解析 `{{...}}` 占位符，防止文档与代码漂移（示例模板见 [agent-receipt.example.md](../templates/agent-receipt.example.md) 与 [state-machine.example.md](../templates/state-machine.example.md)）。
- **严格只读边界**：对业务代码仓与知识库**严格只读**，严禁自动修改源码、自动提交或推送业务分支；仅输出结构化 JSON 探针快照供 CLI 或可选控制台消费。

---

## 五、轻量可视化控制台（可选接入，非必装）

- **架构演进**：原 Go 单二进制 `harness-console` 已退役，改为**通过 CLI + JSON 消费看板（`kanban_cli`）与探针快照（`ops_probes` / `doc_drift_probe`）的轻量可视化控制台（可选接入，非必装）**。
- **边界约束**：
  - 核心门禁、看板流转与运维巡检 100% 通过无状态 CLI 独立运行，不依赖任何常驻 Web 服务；
  - 可选控制台默认只读优先、仅消费本地脱敏 JSON 快照与窄化 `.md` 预览（仅放行常规 3 层 `<project>/<topic>/<file>.md`，防软链与目录穿越），绝不回显明文密钥或完整 shell 命令。

---

## 六、安全边界诚实声明与 Hook 迭代边界

> **本地仓级门禁 / 应用层 Hook ≠ OS（操作系统）强隔离沙箱**

- `git_guard.py`（含 Orca AGY 默认顶层主控权限门禁）、`scope_guard.py`、`receipt_check.py` 与 `with_live_service.py` 属于应用层防误操作、资源回收与事后审计护栏，**无法隔离**仓外任意路径读写、环境变量/凭据读取或外网访问；Codex 不共用 `git_guard.py`，解释器内联写（如 `python -c`）依赖规则与原生沙箱兜底。
- 未通过独立 OS / VM 强隔离验证前，严禁无人值守自动修改业务仓或自动合入主干；处理不可信外部仓库或高危脚本时，必须叠加原生客户端沙箱或人工逐步审批。
- **Hook 迭代防拖长经验（面向二次开发者）**：新增或调整防误 Hook 前先锁死 Threat Model（威胁模型）边界——不把防误 Hook 当 OS 沙箱做无限加固，不在主线陷入偏门 Shell 词法对抗军备竞赛；开发与返修轮仅跑受影响单测，终审再跑全量回归。
