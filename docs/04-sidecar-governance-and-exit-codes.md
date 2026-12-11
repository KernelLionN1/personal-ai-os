<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 04 · 独立侧边治理包与统一退出码

> **本册定位**：阐明独立侧边治理包（`~/ws/env/governance/`）的 Sidecar 解耦边界、版本化 SPI 契约、三道确定性熔断器、外部副作用 HITL 红线、五层纠偏分流、`docs-check` 防脱节体检与单次独立 Git 提交回退机制。
> - 总览入口：[00 · 架构总览](00-architecture-overview.md) · 上一册：[03 · Layer 3 参谋长总控与动态分批编排](03-layer3-chief-of-staff-and-orchestration.md) · 配套模板：[exit_codes.example.json](../templates/exit_codes.example.json) · [pre-commit.budget.example](../templates/pre-commit.budget.example)

---

## 一、Sidecar（侧边）解耦原则：随时可黑盒拔除

`~/ws/env/governance/`（`aios-governance`）采用纯 Python 3.11+ 标准库实现，**零外部依赖、默认严格只读**：

1. **严格单向依赖**：`governance/` 仅单向读取 Layer 2 产出的 JSONL 事实事件流与 Layer 1 的 `exit_codes.json`（只读；文件缺失、损坏或单个退出码缺项时自动降级至侧边治理内置退出码映射）。
2. **核心零耦合**：`capabilities/scripts/` **严禁 `import governance`**（由边界单测强制守卫）。即使将整个 `governance/` 目录移除，三层核心（资产、执行、参谋长编排）仍可 100% 正常运行。
3. **默认只读**：诊断引擎与 CLI 仅输出结构化只读建议（`GovernanceAdvice`），**严禁直接修改业务仓库或 `capabilities/` 下的任何文件**。

---

## 二、版本化 SPI（服务提供者接口）契约

所有核心数据对象均为不可变结构并携带显式 Schema 版本，通过 `typing.Protocol` 预留插件化扩展点（`VerifierAdapter`、`Optimizer`）：

```text
FactEvent (governance.fact_event/v1)
    │   不可变事实事件：run_id / source / raw_exit_code / summary
    │                  / target_path / rule_id / evidence_path
    │                  / has_external_side_effect
    ▼
VerifierAdapter（默认 DefaultVerifierAdapter · 只读消费 exit_codes.json）
    │   归一化退出码分类 + 规范化 error_signature（剥离行号噪声）
    ▼
NormalizedVerdict
    │   exit_class ∈ { PASS | FIXABLE | FATAL | PREFLIGHT }
    ▼
Optimizer（默认 RuleBasedOptimizer · 零外部依赖 · 三道确定性熔断器）
    │
    ▼
GovernanceAdvice (governance.advice/v1)
        decision ∈ { PROCEED | ADVISE_RETRY | ESCALATE | PROPOSE_OPTIMIZATION }
        + attempt_count / budget_remaining / triage_layer / minimal_fix_brief
```

### 退出码归一化约定（对齐 `exit_codes.json`）
- `0` → `PASS`
- `1` → `FIXABLE`
- `2` / `4` → `FATAL`（具体 CLI 可在 `cli_overrides` 中声明合法特例，如 `verify_router` 的 `4` 归为 `FIXABLE`）；`126` / `127`（权限不足/命令缺失）源自侧边治理内置降级映射，归为 `FATAL`
- `3`（`DEGRADED`）→ 治理层强制收紧为 `PREFLIGHT`（子系统降级不可盲目自动重试）
- `10` → `PREFLIGHT`（环境、凭证、端口或外部副作用前置阻塞）；`64` / `78`（命令语法/配置错误）源自侧边治理内置降级映射，归为 `PREFLIGHT`

---

## 三、三道确定性熔断器与外部副作用 HITL 红线

`RuleBasedOptimizer` 在单次 `run_id` 的完整历史上下文上依次执行三道不可绕过的熔断判定：

| 熔断器 | 触发条件 | 裁决结果 | 工程意义 |
| --- | --- | --- | --- |
| **熔断器 1 · 外部副作用永走 HITL** | 任意事件标记 `has_external_side_effect=True`（发消息、推送远端、改线上配置、跨仓写操作等） | 立即 **`ESCALATE`** | 外部副作用永远由人类拍板，禁止任何自动重试或静默执行。 |
| **熔断器 2 · 硬错误与历史熔断不可洗白** | 命中 `FATAL` / `PREFLIGHT`，或同一次 `run_id` 历史中已触发过硬熔断（即使后续出现 `PASS` 或 `FIXABLE`） | 立即 **`ESCALATE`** | 环境缺失、策略违规或历史硬失败绝不可靠盲目重试或后续事件「洗白」。 |
| **熔断器 3 · 重复签名与重试预算上限** | 连续两次命中相同 `error_signature`（原地打转），或失败次数达到硬上限 `MAX_RETRIES = 3` | 立即 **`ESCALATE`** | 防止 Agent 陷入死循环烧 Token；若前期同一错误签名累计出现 `≥ 2` 次后最终 `PASS`，输出 **`PROPOSE_OPTIMIZATION`** 提示沉淀规则。 |

仅当未命中上述三道熔断器、且当前为 `FIXABLE` 且尚有剩余预算时，才返回 `ADVISE_RETRY` 并附带精简的 `minimal_fix_brief`。

---

## 四、五层纠偏分流（Triage Priority）

出现失败或重复痛点时，引擎按「**越靠近代码与静态确定性、越低维护成本优先**」的顺序，将问题确定性路由至五层纠偏目标，防止所有问题都往 `AGENTS.md` 或 Prompt 里堆砌负面禁令：

| 优先级 | 纠偏层 | 适用问题类型 | 典型落地手段 |
| --- | --- | --- | --- |
| **1** | **`1. Codebase`** | 业务实现缺陷、类型错误、单元测试/契约测试失败 | 修复源码并补齐 Red→Green 测试 |
| **2** | **`2. Static Analysis`** | 语法/风格违规、已知反模式、退出码或前置检查缺口 | 下沉为 `Ruff`/`ESLint`/`ast-grep` 规则或 `pre_review_check` |
| **3** | **`3. Rules`** | 跨模块硬红线、权限与边界约束（如 `AGENTS.md`、`capabilities/rules/`） | 精炼修订规则并受 `pre-commit` 预算门禁（`≤ 2 KB` / `≤ 100` 行）约束 |
| **4** | **`4. Skills`** | 特定领域方法论或可复用作业流缺口（`SKILL.md`） | 更新或补充对应长尾 Skill |
| **5** | **`5. Style/Memory`** | 个人表达偏好、术语一致性、高信号复盘教训 | 记录至 `glossary/` 或经 `ai-memory` 人工审查沉淀 |

---

## 五、防脱节体检（`docs-check`）与单次独立 Git 提交回退

### 5.1 周期只读文档鲜度体检：`docs-check`
架构演进最常见的腐化是「代码已重构、蓝图与索引仍停留在旧版本」。`governance` 内置只读 `docs-check` 子命令，用于周检核心架构文档与 `MANIFEST.md` 的存在性与鲜度（解析 YAML frontmatter `updated: YYYY-MM-DD` 或文件 mtime，默认阈值 `7` 天）：

```bash
# 诊断事实事件流（只读 JSON 输出）
PYTHONPATH=~/ws/env/governance python3 -m governance diagnose \
  --events /path/to/events.jsonl \
  --max-retries 3 \
  --json

# 周期检查核心文档鲜度与脱节风险（只读，不改任何文件）
PYTHONPATH=~/ws/env/governance python3 -m governance docs-check \
  --max-age-days 7 \
  --json
```

### 5.2 单次独立 Git 提交可回退
- 每次治理规则升级、退出码覆写调整或 `ast-grep` 规则转正（`warning -> error`），**必须落在独立的原子 Git 提交**，不与业务功能代码混提；
- 若新规则产生误报或过度防御，标准 **`git revert <commit>`** 即可秒级无痛回退。

### 5.3 配套规范预算门禁
真源仓提交前配合 [templates/pre-commit.budget.example](../templates/pre-commit.budget.example)（基于 Git index 的 `git show :path` + `git ls-files --cached -z` 校验），硬守根目录 `AGENTS.md ≤ 150` 行且 `≤ 2048 B`、专题规则 `≤ 100` 行与负面禁令上限，倒逼「加一条新规则前先删或下沉一条旧规则」。
