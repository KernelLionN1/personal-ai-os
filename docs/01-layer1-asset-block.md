<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 01 · Layer 1 静态资产块（0 执行态与确定性查询）

> **本册定位**：定义静态能力真源、统一存放拓扑、`exit_codes.json` 单一真值源、模板 SSOT（`registry.yaml`）、Three-Zone Vault 边界与对外确定性 CLI 契约。实时技能/脚本清单与版本锁以 `~/ws/env/MANIFEST.md`、`~/ws/env/bootstrap/lock.json` 与 CLI + JSON 探针快照（`ops_probes` / `doc_drift_probe`）为准，本册不写死动态计数。
> - 总览入口：[00 · 架构总览](00-architecture-overview.md) · 下一层：[02 · Layer 2 执行与毫秒级无状态门禁](02-layer2-execution-block.md) · 交互画布：[architecture-workbench.canvas](../diagrams/architecture-workbench.canvas)

---

## 一、Layer 1 两条硬红线

1. **0 执行态（Zero Execution State）**：资产块只承载静态定义（Skills / Rules / Agents / MCP / `exit_codes.json`）、知识库与纯确定性查询/写前校验接口，**严禁保存运行期任务队列、锁文件、会话状态或后台调度进程**。
2. **AST（抽象语法树）零反向 `import`**：`capabilities/tests/test_layer_boundary.py` 通过 AST 静态扫描强制锁死——资产侧模块（`aihub`、`aihub_core`、`context_loader`、`mcp-call`、`memory_review`、`exit_codes`）严禁 `import` 执行侧模块（`hooks`、`receipt_check`、`verify_router`、`with_live_service`、`ops_probes`、`doc_drift_probe`）或侧边 `governance/`，确保单向依赖永不被破坏。

---

## 二、左→中→右单向收敛与统一资产矩阵

为消除多编码客户端手工复制造成的配置漂移，静态资产采用 **「上游来源 → 中央唯一真源 → 四端软链投影与 CLI 消费」** 单向收敛模型：

```text
[上游与外部来源]                   [中央唯一静态真源 · Layer 1]               [四端投影与只读消费]
~/.agents/skills/       ──import─▶ ~/ws/env/capabilities/skills/  ──sync──▶ Codex / Claude / Cursor / Antigravity
~/ws/env/upstream/cli/  ──封装──▶ ~/.local/bin/<wrapper>          ──调用──▶ pre_review_check / 按需手调 CLI
退出码语义约定           ──固化──▶ capabilities/scripts/exit_codes.json ──▶ Layer 2 门禁 + Sidecar governance/
原始拆书/剪藏/笔记       ──沉淀──▶ ~/ws/localStore/{daily,wiki}   ──门禁──▶ aihub vault check-write / search
项目导航与经验摘要       ──索引──▶ ~/ws/env/MANIFEST.md           ──查询──▶ ai-context --json / mcp-call
```

### 统一资产存放矩阵

| 资产类型 | 唯一真源目录 | 分发 / 消费机制 | 治理约束 |
| --- | --- | --- | --- |
| **自研 CLI 与退出码真源** | `~/ws/env/capabilities/scripts/` | 软链至 `~/.local/bin/`（`aihub`、`ai-context`、`ai-memory`、`mcp-call`、`ai-html`）+ `exit_codes.json` | 严格遵守 AST 边界与 `--json` 契约；不新建顶层重型子系统包。 |
| **Skill（技能）** | `~/ws/env/capabilities/skills/` | `aihub sync` 幂等软链分发至四端；高频直挂，长尾经 `skill-router` 两层按需读取 | 禁止全量注入客户端常驻上下文；外部宿主内置 Skill 走 `external_managed_skills` 白名单豁免。 |
| **Agent 角色 / Rule / MCP** | `~/ws/env/capabilities/{agents,rules,mcp}/` | 薄全局入口 `AGENTS.md`（`≤ 2 KB`、`≤ 150` 行）常驻，专题规则（单文件 `≤ 100` 行）按需直读；低频 MCP 仅登记 `mcp/registry.yaml` | 由基于 Git index 的 `pre-commit` 预算门禁自动防膨胀（见 [pre-commit.budget.example](../templates/pre-commit.budget.example)）。 |
| **文档与回执模板 SSOT** | `~/ws/env/capabilities/templates/` | 索引登记于 `registry.yaml`（JSON 兼容 YAML，纯 stdlib 解析），覆盖状态机、架构提案、评审简报与统一 Agent 回执 | **统一按 `registry.yaml` 选路，禁止 AI 自造回执模板**；正式文档须声明 `template_id` 并清零 `{{...}}` 占位符，由 `doc_drift_probe` 自动校验漂移（脱敏示例见 [agent-receipt.example.md](../templates/agent-receipt.example.md) 与 [state-machine.example.md](../templates/state-machine.example.md)）。 |
| **第三方源码 CLI** | `~/ws/env/upstream/cli/` | 通过薄 Wrapper 暴露至 `~/.local/bin/` | 外部源码与自研资产解耦，不污染 `capabilities/` 主干。 |
| **项目级静态上下文** | `~/ws/env/projects/<repo>/{context,summaries}/` | 由 `ai-context` 与 `MANIFEST.md` 统一索引 | 跨 Worktree 共享，严禁含明文凭据与瞬态运行产物。 |

---

## 三、`exit_codes.json`：跨层退出码单一真值源

`~/ws/env/capabilities/scripts/exit_codes.json`（样例见 [templates/exit_codes.example.json](../templates/exit_codes.example.json)）属于 Layer 1 静态语义契约，由 `exit_codes.py` 封装读取，供 Layer 2 门禁与侧边 `governance/` 单向只读消费：

- **通用基线退出码（`codes`）**：
  - `0` → `PASS`（`proceed`）
  - `1` → `FIXABLE`（`fix_and_retry`）
  - `2` → `FATAL`（`block_and_escalate`）
  - `3` → `DEGRADED`（`warn_and_fallback`；侧边治理自动收紧为 `PREFLIGHT` 防盲目重试）
  - `4` → `FATAL`（`fix_config_or_route`）
  - `10` → `PREFLIGHT`（`request_env_or_approval`）
- **按工具精细覆写（`cli_overrides`）**：允许单个门禁在不破坏全局语义的前提下声明特例（例如 `verify_router` 的 `exit 4` 表示工作树未提交 `NEED_COMMIT` / `FIXABLE`；`receipt_check` 的 `exit 2` 在治理层归一化为 `FIXABLE` 以指导返修）。

---

## 四、Three-Zone Vault（`~/ws/localStore/`）三区边界

知识大仓库按写权限严格划分为三个一级分区，**严禁 Agent 全库递归扫描**：

| 目录分区 | 主写角色 | 写入门禁与定位 |
| --- | --- | --- |
| **`dailyStore/`** | **人类主写** | 个人工作流、精读笔记、待整理剪藏（如收件区）；受 `aihub vault check-write` 保护，**严禁 Agent 静默覆写已有文件**。 |
| **`glossary/`** | **人机共维护** | 跨项目轻量名词与术语映射表（先读 `glossary/index.md`），避免概念漂移。 |
| **`llm_wiki/`**（独立 Git 仓） | **Agent 主写 · 人类只读** | 跨项目长期沉淀的知识库；仅允许由人类从 `dailyStore/` 或 `ai-memory` 手选晋升，写前必过 `aihub vault check-write --json` 核查 `_meta/articles.json` 返回 `ok: true`，绝不按定量指标自动批量灌入。 |

---

## 五、Layer 1 确定性 CLI 契约

Layer 2 与 Layer 3 消费资产块时，一律走确定性 CLI（`stdout` 仅输出单个 JSON，`stderr` 仅写诊断）：

| CLI 接口 | 核心职责 | 确定性与 `Fail-Closed` 契约 |
| --- | --- | --- |
| **`ai-context --cwd <dir> --query "<task>" --json`** | 跨 Worktree 自动溯源主仓，优先自动纳入当前仓 `AGENTS.md`（`project-agents`）、`docs/ai-context/README.md`（`project-ai-context`）与 `docs/ai-context/ARCHITECTURE.md`（`project-architecture`），按任务装配有序、限量冷启动上下文（建议一级 `ARCHITECTURE.md` 直接点名核心真源入口类名与路径） | 底层检索异常时显式返回 `degraded: true` 或 `exit 3`，**严禁静默返回空列表**。 |
| **`ai-memory`** | 任务结束复盘与高信号经验候选审查（`importance >= 4`） | 隔离临时纠偏与核心规则写权限；只有经人工确认的系统性经验才晋升至规范或 `llm_wiki/`。 |
| **`aihub vault check-write --json`** | 写入知识库前的硬性安全门禁 | 拦截 `dailyStore/` 已有文件覆写、越界/符号链接逃逸及 `llm_wiki/_meta/articles.json` 重复词条；违规一律 `exit 2`。 |
| **`mcp-call`** | 低频外部 MCP 按需单次拉起桥接 | 支持 `servers` / `tools` / `call`，替代常驻 MCP 进程。 |
| **`aihub manifest [--check]` / `doctor` / `sync` / `audit`** | 资产全景生成、多端软链体检、幂等同步与只读审计 | `manifest` 确定性零漂移、白名单脱敏；`doctor` 正常态要求 `0 failure`；`audit` 纯只读提案，绝不自动改写规则或代码。 |
| **`ai-html`** | 里程碑节点只读 HTML 可视化报告生成 | 纯静态产出，无服务端依赖。 |

> **关联模板**：[AGENTS.md.example](../templates/AGENTS.md.example) · [agent-receipt.example.md](../templates/agent-receipt.example.md) · [state-machine.example.md](../templates/state-machine.example.md) · [exit_codes.example.json](../templates/exit_codes.example.json) · [pre-commit.budget.example](../templates/pre-commit.budget.example)
