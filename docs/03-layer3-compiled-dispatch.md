<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 03 · Layer 3 编译调度层与轻量演进闭环

> **本册定位**：阐明如何在「0 新子系统包、0 常驻守护进程」约束下，通过同源契约串联受控派单与事后验真，并完成工程痛点固化与知识手选晋升。可复制模板见 [templates/](../templates/contract.coding.json) 与 [README](../README.md)。
> - 总览入口：[00 · 三层全景与架构基线](00-architecture-overview.md) · 下一层：[02 · Layer 2 执行块（原生宿主与确定性门禁）](02-layer2-execution-block.md) · 架构图：[三层轻量架构全景图](../diagrams/architecture.svg)

---

## 一、为什么「0 新包」不会退化成重型平台

Layer 3（编译调度层）不是后台服务、消息队列或独立编排框架，而是**架在现役 CLI（命令行界面）与 Orca 之上的薄协议组合层**：

1. **原位加固、零新顶层包**：契约校验与规则内联直接落在现役 `capabilities/scripts/aihub_core/agents.py`，不新建 `prompt_compiler/`、`digital_twin/`、`transport/` 或 `sandbox/` 包。
2. **复用现役唯一载体**：传输复用 Orca，多票状态复用 `ai-flow`，事后验真复用 `scope_guard.py` 与 `pre_review_check.py`，版本审批与回滚直接复用 Git。
3. **无后台常驻成本**：平时 0 常驻进程、0 数据库维护，仅在需要跨边界约束或沉淀重复痛点时按需手动唤起。

---

## 二、90/10 双轨执行契约（示意比例，非硬性统计）

| 执行轨道 | 适用场景 | 执行路径 | 额外仪式成本 |
| --- | --- | --- | --- |
| **轨道 A · 原生直跑（示意 ~90%）** | 日常单会话改代码、修 Bug、问答、查文档 | 直接在 Codex / Claude Code / Cursor / Antigravity 对话；仅靠薄 `AGENTS.md`、按需 `ai-context --json` 与 `git_guard.py` | **0 外部编译器 · 0 契约 JSON · 0 中间文件** |
| **轨道 B · 编译调度（示意 ~10%）** | 跨 Worktree（工作树）派单、独立只读评审、多票并行、受控批量重构 | 编写 `contract.json` → `aihub brief --contract --inline-rules`（已同步且确认预加载原生角色的命名会话显式加 `--thin` 防模板重复注入；通用 Orca 会话沿用默认完整包）→ Orca 派发（多票叠加 `ai-flow`）→ `scope_guard --contract` 独立验真 | 单票 3 条确定性命令；多票按需启 `ai-flow` |

---

## 三、同源 9 键 `contract.json` 闭环

为消除「派单口头说一套、验收手工输另一套」的参数漂移，派单编译与交卷门禁强制消费**同一份 `contract.json`**：

```text
contract.json（唯一任务契约 · 严格 9 键 Schema）
      │
      ├──[1. 派单编译]──▶ aihub brief --contract <file> --inline-rules [--thin] [--skill <name>] --out brief.md
      │                   • Fail-Closed 校验：拒未知键 / 重复键 / 冲突 --task；写模式拒空/根/../绝对 allowed_paths
      │                   • 模板防重分流：通用或来源不明会话用默认完整包；已同步且确认预加载原生角色定义的命名会话显式传 --thin，
      │                     省略静态角色正文，仅保留本次动态技能、项目门禁、契约、内联规则、上下文指针、任务正文与 [执行门禁] 尾注
      │                   • 静态内联角色 on_demand_rules，按需动态挂接 --skill / --inline-skill，自动叠加
      │                     projects/<your-repo>/agent_overlays/{common.md,<role>.md} 项目门禁，生成 asset_sha256（覆盖实际输出正文，不代表宿主已加载的角色版本）
      │                   • 支持 `--resolve-model [--json]` 按 `ai-hub.yaml` `model_slots` 解析目标客户端动态模型槽位（未显式开启时拒绝静默忽略模型覆写）
      │                   • 任务门禁尾注按有效 readonly 与角色职责生成：唯一研发只读角色（code-reviewer）自检强制 --no-record（挂载 code-audit / live-verify-gate 时附 --expect-audit / --expect-live），只读契约下的可写角色自动跳过可写 TDD 门禁，非编码可写角色不收到不可执行的编码预检与回执命令
      │
      ├──[2. 单通道派发]─▶ Orca 派发至目标原生 Agent（独立 Worktree；多票时由 ai-flow 管独占 claim）
      │
      └──[3. 交卷验真]──▶ scope_guard.py --repo <wt> --contract <file> --json
                          • 复读同一份 contract.json 的 base_commit / allowed_paths / readonly
                          • 随后接 pre_review_check.py (ast-grep + dryer) 与业务仓 affected_tests verify
```

- **合法 9 键白名单**（源码真源 `aihub_core/agents.py:ALLOWED_CONTRACT_KEYS`）：
  `schema_version`、`task_id`、`base_commit`、`role`、`task`、`objective`、`readonly`、`allowed_paths`、`checks`。
- **只读模式强约束**：当 `readonly: true` 时，交卷阶段任何 1 字节工作树修改或新增未跟踪文件都会被 `scope_guard.py` 直接判失败。
- **静态样例**：[编码契约模板](../templates/contract.coding.json) · [只读评审契约模板](../templates/contract.readonly.json)。
- **防冲突与无头角色精简原则**：面向人类交互的上游 Skill（技能，含用户反问、默认跑全量测试或嵌套拉起子代理等指令）保留在主控或交互入口，**禁止**全量内联或登记为无头（Headless）叶子角色的常规触发技能；叶子角色在自身 YAML（数据序列化格式）护栏中固化极简、无冲突的执行基线，特定技术栈与项目专属门禁通过 `--skill` / `--inline-skill` 或 `agent_overlays/{common.md,<role>.md}` 按需叠加。
- **按执行边界拆分的 4 个正交共享角色**（`capabilities/agents/shared/*.yaml`，研发线严格收敛为 `1 coder 写 + 1 code-reviewer 读`，全局零项目硬编码）：
  - `chief-of-staff`（编排主控，不直接写业务源码；按 `verify_router.py` 变更面路由并行扇出独立只读 `code-reviewer` 会话，并用 `receipt_check.py --fail-on-block` 把关合并）；
  - `coder`（全栈 TDD（测试驱动开发）实现与返修执行者：护栏内聚无冲突垂直切片基线，不内联重型交互 Skill，通过 `aihub brief --skill` 按任务动态挂载专业栈技能）；
  - `code-reviewer`（唯一研发只读评估基座：默认单叶子完成 Spec（需求规格）同步 + Standards（编码规范）双轴审查与项目门禁叠加，不嵌套再派子代理；需要深度体检/反例猎手或无 Mock 实机验真时，通过 `aihub brief --role code-reviewer --skill code-audit` 或 `--skill live-verify-gate` 动态挂载，原 `code-auditor` 已降格收口为长尾 Skill `code-audit`）；
  - `content-distiller`（多媒介拆解与知识库三分区沉淀）。

---

## 四、轻量演进 3 步闭环（0 新引擎）

不建后台自动挖掘或打分引擎，将「未知工程痛点 → 确定性规则/工具」的熵减闭环直接挂在 Layer 3 上。**触发门槛**：同类工程痛点真实重复出现 **`≥ 2` 次**，或由人类**显式提名**。

1. **Step 1 · 有时限隔离试跑（Explore）**：
   - 通过 Orca 开启 1 次有时限只读或独立 Worktree 会话，在 `~/ws/scratch/explore/<topic>/` 用真实正例（必检出）与合法易混负例（零误报）验证最小原型；探索失败直接清理 `scratch` 目录，零残留。
2. **Step 2 · 复验并优先并入旧模块（Verify & Crystallize）**：
   - **静态检查类** → 编写 1 个 `ast-grep` YAML（数据序列化格式）规则放入 `~/ws/env/projects/<your-repo>/factory/rules/ast-grep/`（参考 [ast-grep-rule.example.yml](../templates/ast-grep-rule.example.yml)），初设 `severity: warning` 随日常 `pre_review_check.py` 零成本灰度观测，确认零误报后改 1 词 `severity: error` 转正阻断；
   - **确定性代码变换类** → 并入现役 `ctrim` 子模块并补齐单测，严禁新建顶层脚本；
   - **纯经验教训类** → 仅在踩真实坑、被纠正或独立评审 `NO_GO` 时，用 `ai-memory append` 记录高信号条目（`importance ≥ 4`）。
3. **Step 3 · Git 即人工审批（HITL，人在回路）**：
   - 人类复现单测并审阅 `git diff` 后手动提交入库，按需刷新 `~/ws/env/bootstrap/lock.json`；回滚即标准 `git revert`。
   - 低频只读定时批处理仅在完成跨机复刻与独立隔离验证后按需评估，**无人值守自动写业务仓永为禁区**。

---

## 五、`dailyStore → llm_wiki` 手选晋升流

- **默认留存人类区**：个人读书笔记、长文精读与剪藏默认沉淀在 `~/ws/localStore/dailyStore/`，**严禁按周/月定量指标自动批量灌入 `llm_wiki/`**。
- **人工挑选与写前硬门禁**：
  1. 人类从 `dailyStore/` 或 `ai-memory review` 中手选具有跨项目长期价值的硬结论；
  2. 写入前必须执行 `aihub vault check-write --target llm_wiki/<路径> --source-id <ID> --json`，自动核验路径合法性、符号链接边界与 `llm_wiki/_meta/articles.json` 去重；
  3. 仅在返回 `ok: true` 时才授权写入 `llm_wiki/`，最终由 Git 提交留痕。
