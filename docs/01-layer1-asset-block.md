<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 01 · Layer 1 资产块（静态真源与确定性查询）

> **本册定位**：定义静态能力真源、统一存放拓扑与对外确定性 CLI（命令行界面）契约。实时技能/脚本清单与版本锁分别以 `~/ws/env/MANIFEST.md`、`~/ws/env/bootstrap/lock.json` 与 `harness-console` 为准，本册不写死动态计数。
> - 总览入口：[00 · 三层全景与架构基线](00-architecture-overview.md) · 架构全景图：[三层轻量架构全景图](../diagrams/architecture.svg) · 下一层：[02 · Layer 2 执行块（原生宿主与确定性门禁）](02-layer2-execution-block.md)

---

## 一、资产块两条硬红线

1. **0 执行态（Zero Execution State）**：资产块只承载静态定义、知识库与纯确定性查询/校验接口，严禁保存运行期任务队列、锁文件、会话状态或后台调度进程。
2. **AST（抽象语法树）零反向 `import`**：`capabilities/tests/test_layer_boundary.py` 通过 AST 静态扫描强制锁死——资产侧模块（`aihub`、`aihub_core`、`context_loader`、`mcp-call`、`memory_review`）严禁 `import` 执行侧模块（`ai_flow`、`receipt_check`、`hooks`），确保单向依赖永不被破坏。

---

## 二、左→中→右能力桥接与统一资产存放矩阵

资产块采用 **「左（外部/生态来源）→ 中（中央唯一真源）→ 右（确定性对外接口与四端投影）」** 的单向收敛模型，消除多客户端手工复制造成的配置漂移：

```text
[左侧 · 上游与外部来源]              [中央 · 唯一静态真源]                    [右侧 · 四端投影与 CLI 消费]
~/.agents/skills/        ──收口──▶  ~/ws/env/capabilities/skills/  ──sync──▶  Codex / Claude / Cursor / Antigravity
~/ws/env/upstream/cli/   ──封装──▶  ~/.local/bin/<wrapper>         ──调用──▶  pre_review_check / 按需手调 CLI
原始拆书/剪藏/笔记        ──沉淀──▶  ~/ws/localStore/{daily,wiki}   ──门禁──▶  aihub vault check-write / search
项目导航与经验摘要        ──索引──▶  ~/ws/env/MANIFEST.md           ──查询──▶  ai-context --json / mcp-call
```

### 统一资产存放矩阵

| 资产类型 | 唯一真源目录 | 暴露 / 分发机制 | 治理约束 |
| --- | --- | --- | --- |
| **自研 CLI** | `~/ws/env/capabilities/scripts/` | 软链至 `~/.local/bin/`（如 `aihub`、`ai-context`、`ai-memory`、`mcp-call`） | 必须遵守 AST 边界红线与 `--json` 契约；不新建顶层子系统包。 |
| **第三方源码 CLI**（如 `ub-mode`） | `~/ws/env/upstream/cli/` | 通过薄 Wrapper（包装脚本）暴露至 `~/.local/bin/`（如 `dryer`、`crapper`、`mutator`） | 源码/构建物与自研资产解耦，不污染 `capabilities/` 主干。 |
| **外部 Skill（技能）** | `~/.agents/skills/` → `~/ws/env/capabilities/skills/` | 由 `aihub sync` 幂等软链分发至四端，长尾技能经 `skill-router` 两层按需路由 | 不全量注入客户端上下文；实时列表以 `MANIFEST.md` 为准。 |
| **Agent（智能体）角色 / Rule（规则） / MCP（模型上下文协议）** | `~/ws/env/capabilities/{agents,rules,mcp}/` | 薄全局入口 `AGENTS.md`（≤ 2 KB）常驻，细则按需内联或直读；低频 MCP 仅登记在 `mcp/registry.yaml` | 禁止常驻加载全部长文档与低频 MCP Tool Schema（工具模式定义）。 |
| **项目级静态上下文** | `~/ws/env/projects/<your-repo>/{context,summaries}/` | 由 `ai-context` 与 `MANIFEST.md` 统一索引 | 跨 Worktree（工作树）共享，不含明文账号与瞬态运行产物。 |

---

## 三、确定性 CLI 接口契约

Layer 2 与 Layer 3 消费资产块时，一律通过以下确定性 CLI 接口，严禁模型直接全盘递归扫描磁盘：

| CLI 接口 | 核心职责 | 确定性与 `Fail-Closed（故障闭合）` 契约 |
| --- | --- | --- |
| **`ai-context --cwd <dir> --json`** | 跨 Worktree 自动溯源主仓，按任务关键词装配有序冷启动上下文 | `stdout` 仅输出单个 JSON，`stderr` 仅写诊断；底层检索异常时显式返回 `degraded: true` 或 `exit 3`，**严禁静默返回空列表**。 |
| **`aihub vault check-write --json`** | 写入知识库前的硬性安全门禁 | 拦截 `dailyStore/` 已有手记覆写、越界/Symlink（符号链接）逃逸及 `llm_wiki/_meta/articles.json` 重复词条；违规一律 `exit 2`（`EXISTING_FILE_PROTECTED` / `DUPLICATE_WIKI_ARTICLE` / `OUTSIDE_VAULT`）。 |
| **`mcp-call`** | 低频外部 MCP 按需单次拉起桥接 | 支持 `servers` / `tools` / `call`，替代常驻 MCP 进程，避免上下文膨胀。 |
| **`aihub manifest [--check]`** | 原子生成与校验 `~/ws/env/MANIFEST.md` | 确定性零漂移、白名单脱敏；作为全机资产实时目录，严禁手工修改生成文件。 |
| **`aihub doctor`** | 资产与多端软链健康体检 | 核查真源路径、四端软链与单点约束，正常状态要求 `0 failure`。 |
| **`aihub audit --since 7d`** | 纯只读轻量体检与改进提案 | 基于 Hook（钩子）拦截与高信号记忆输出只读建议，绝不自动改写规则或代码。 |

---

## 四、知识大仓库（`~/ws/localStore/`）三区边界

| 目录分区 | 主写角色 | 写入约束与定位 |
| --- | --- | --- |
| **`dailyStore/`** | **人类主写** | 个人工作流、架构文档、读书笔记与剪藏；受 `aihub vault check-write` 保护，严禁 Agent 静默覆写已有文件。 |
| **`glossary/`** | **人机共维护** | 跨项目轻量名词与术语映射表，避免概念歧义。 |
| **`llm_wiki/`**（独立 Git 仓） | **Agent 主写 · 人类只读** | 长期沉淀的跨项目硬结论知识库；仅允许由人类从 `dailyStore/` 手选晋升，且写前必须通过 `aihub vault check-write --json` 核查 `_meta/articles.json` 返回 `ok: true`。 |

> **关联入口**：
> - 查看三层实时依赖与架构图：[三层轻量架构全景图](../diagrams/architecture.svg)
> - 查阅模板样例：[AGENTS.md.example](../templates/AGENTS.md.example)
