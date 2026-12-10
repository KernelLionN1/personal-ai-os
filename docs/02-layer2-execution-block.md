<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 02 · Layer 2 执行块（原生宿主与确定性门禁）

> **本册定位**：定义微观编码执行宿主、事前/事后确定性门禁链、多票状态机与只读观测边界。实时单测与多仓状态以 `harness-console` 与 `bootstrap/lock.json` 为准，本册不写死动态数字。
> - 总览入口：[00 · 三层全景与架构基线](00-architecture-overview.md) · 上一层：[03 · Layer 3 编译调度层与轻量演进闭环](03-layer3-compiled-dispatch.md) · 下一层：[01 · Layer 1 资产块（静态真源与确定性查询）](01-layer1-asset-block.md) · 架构图：[三层轻量架构全景图](../diagrams/architecture.svg)

---

## 一、四大原生宿主 + Orca（微观推理完全放手）

- **原生宿主**：Codex、Claude Code、Cursor、Antigravity 各自独立承担微观代码理解、TDD（测试驱动开发）循环与上下文压缩；Harness（运行约束壳）**绝不接管**客户端内部推理循环。
- **Orca 单通道编排**：作为唯一异构派单与多 Worktree（工作树）隔离宿主（同机与配对远程 `--on` 通用），不自建第二套无头 CLI（命令行界面）调度器。
- **外部宿主原生 Skill 所有权隔离**：由宿主客户端（如 Orca）随版本自动维护的内置 Skill，通过 `ai-hub.yaml` 的 `external_managed_skills` 白名单声明外部所有权；`adapters.py` 共享 `is_external_managed_skill` 精确判断（`check_health` 先检损坏符号链接再豁免有效外部目录，`import_unmanaged_skills` 跳过白名单防误导入）。
- **规范预算 `pre-commit` 门禁**：真源仓提交前通过基于 Git index（`git show :path` + `git ls-files --cached -z`）的 Hook 单源校验 `ai-hub.yaml` 字节预算与规则行数上限，详见 [04 · 上下文治理与本地体检手册](04-context-governance-and-audit.md) 与 [templates/pre-commit.budget.example](../templates/pre-commit.budget.example)。
- **Cursor Hook（钩子）保护红线**：`aihub sync` 与本机脚本**严禁覆写 `~/.cursor/hooks.json`**，避免破坏 Orca 内置的 `cursor-hook.sh` 状态感知通道。

---

## 二、事前护栏：`git_guard.py`（全局唯一真源 · `Fail-Closed`）

- **唯一真源**：`~/ws/env/capabilities/scripts/hooks/git_guard.py`（严禁在业务仓或工厂目录保留重复副本，由 `engine.py` 持续巡检防复发）。
- **挂载方式**：统一挂入 Antigravity `hooks.json` 与 Claude Code `settings.json`，Codex 独立软链 `git-safety.rules`。
- **`Fail-Closed（故障闭合）` 拦截能力**：
  - 拦截危险 Git 写操作（强制推送、破坏性重置等）与业务仓残留 `.ai/factory` 脑裂；
  - 遇到损坏 JSON、畸形未闭合引号或解析异常一律拒绝放行；
  - 注入 `AIHUB_READONLY=1` 进入只读审计模式时，拦截一切变更工作树的 Git 命令；若审计日志（`~/ws/scratch/logs/hook_audit.jsonl`）写入失败亦直接 `deny`，绝不降级放行。
- **轨道 B 专属非阻塞 `Stop` Hook（`track_b_stop_reminder.py`）**：
  - 正向准入 `AIHUB_TRACK=B`（未设轨道变量、轨道 A、`AIHUB_READONLY=1`、重入、非路由仓、空 diff 与纯文档改动一律零拦截静默返回 `{}`）；仅在命中含 `verify_routes.json` 的业务仓非空代码改动时输出非阻塞 `systemMessage` 轻提醒（子进程探测与路由 7.5s 预算，任何异常或解释器故障兜底退出 `0`）。
  - 通过 `aihub sync`（`ai-hub.yaml` `adapters.claude.stop_hook` → `adapters.py:sync_claude_stop_hook`）幂等接入 Claude Code `settings.json`，使用显式受管标记保留同组用户 Hook，并在备份前硬拒绝大小写无关的 `.cursor`、`hooks.json` 与非系统祖先符号链接。

---

## 三、事后确定性门禁链（托管于 `~/ws/env/projects/<your-repo>/factory/`）

Worker（工作智能体）交卷（如 `worker_done`）仅代表完成执行，**不等于验收通过**；所有跨边界改动必须依次通过以下机器门禁：

| 门禁环节 | 本机载体 | 核查内容与裁决机制 |
| --- | --- | --- |
| **1. 全树越界终审** | `factory/tools/scope_guard.py --contract <json>` | 直读与派单同源的 JSON 契约（`base_commit` / `allowed_paths` / `readonly`），核查单 Git 仓三源 diff、全部 `untracked（未跟踪）` 文件与涉改路径 Symlink（符号链接）逃逸。 |
| **2. 3 秒机械预检** | `factory/tools/pre_review_check.py` | 集成静态结构检查、`factory/rules/ast-grep/*.yml` 规则扫描（`warning` 提示 / `error` 阻断）以及 `dryer` 增量查重（`warning` 灰度观测）。 |
| **3. 按需注释治理（可选）** | `factory/tools/ctrim` | 基于 Python 标准库 `ast`（抽象语法树）+ `tokenize` 的按需专项注释/docstring（文档字符串）治理工具（非通用必经门禁），具备异常原子回滚与 `verify-ast` / `verify-contracts` 校验；禁止自动删除语义不确定的防御代码。 |
| **4. 业务仓权威门禁** | 业务仓自带门禁（如 `uv run python -m scripts.affected_tests verify`） | 校验 `HEAD` 匹配、工作树干净且受影响测试全部通过；合并前永不绕过。 |

### 按需组合式 Generator / Evaluator（生成器 / 评估器）验真闭环（默认绝不侵入日常轨道 A）
- **变更面四档路由（`verify_router.py`）**：读取 `projects/<your-repo>/factory/verify_routes.json`，基于 NUL 分隔 `git diff --name-status -z`（重命名同时评估源与目标路径）确定性路由至 `docs_only / standard / live / ub / live+ub`，并经 `aihub brief --resolve-model --json` 解析 `ai-hub.yaml` 动态模型槽位（配置损坏或槽位解析失败均 `Fail-Closed`）。
- **临时 Worktree 隔离 UB-Diff（`run_ub_diff.py`）**：封装第三方源码 CLI `dryer`、`crapper`（圈复杂度）与 `mutator`（单文件变异测试），强制仅接受干净提交，在 `/tmp` 独占 detached worktree 中运行；自动剥离主仓 `PYTHONPATH` 并逐模块验证导入隔离（`--import-probe-timeout` 默认 `45s`、上界 `600s`），退出时强制回收 PGID（进程组标识符）并核验 `git worktree list` 注销。仅由独立只读会话（`code-reviewer --skill code-audit`）按需触发，默认绝不接入日常自动门禁。
- **托管无 Mock 实机验真（`with_live_service.py` + `live-verify-gate`）**：按动态空闲回环端口拉起本地服务，执行无重定向健康探针与 `--expect-body` 实例身份核验、0700/0600 `O_NOFOLLOW` 脱敏日志与全 PGID 回收校验（`cleanup_verified`）；依赖或凭证缺失时以退出码 `10` 输出结构化 `[LiveVerifyRequest]` 交由人类拍板，绝不静默跳过或假绿。
- **回执强门禁（`receipt_check.py`）**：收口为 `coder` 与唯一研发只读角色 `code-reviewer`，支持 `--expect-audit` 与 `--expect-live`（绑定主控持有的 `with_live_service.py` 受信 JSON 报告、`run_id`、`head_sha`、`smoke_cmd` 与 `cleanup_verified`）；`NO_GO`、`CONDITIONAL_GO` 与 `FINDINGS` 统一置 `blocks_merge=true`（`--fail-on-block` 退出码 `2`），`docs-only` 豁免强制显式 `--base` 与严格文档扩展名白名单校验。

---

## 四、多票状态机：`ai-flow`（唯一业务状态真源）

- **载体**：`~/ws/env/capabilities/scripts/ai_flow/`。
- **启用条件**：仅当大需求拆出多张有依赖关系的票、需要跨会话断点续跑或并发独占认领时启用；单票任务无需启动。
- **确定性保障**：基于 POSIX 文件锁实现独占 `claim`、`policy_sha256` 防规则降级、进程组超时回收与 `resolve-run` 存活围栏（超时且进程存活不明时严禁自动抢票重认领）。

---

## 五、只读观测控制台：`harness-console`

- **载体**：Go 纯标准库单二进制（源码在 `~/ws/env/projects/_shared/harness-console`，安装至 `~/.local/bin/harness-console`），零外部依赖。
- **边界约束**：仅监听本机回环地址 `127.0.0.1:8787`（支持 `-once-json` 单次快照输出），聚合展示多仓版本锁（`bootstrap/lock.json`）、`aihub doctor`、脱敏 Hook 审计与 `obsidian://` 深度跳转；**严格只读**，绝不回显明文密钥或完整 shell 命令，不承担审批写库职责。

---

## 六、安全边界诚实声明

> **本地仓级门禁 ≠ OS（操作系统）强隔离沙箱**

- `scope_guard.py`、`git_guard.py` 与 `receipt_check.py` 属于**本地防误操作与事后审计护栏**，其审计范围仅限于单个 Git 仓库的工作树变更与涉改符号链接。
- 上述工具**无法隔离**仓库外任意路径读写、本机环境变量/敏感凭证读取或外网访问请求。
- 在具备并验证独立 OS / VM（虚拟机）隔离前，严禁在任意机器上启用无人值守自动修改业务仓或自动合入主干；处理陌生外部仓库或高危脚本时，必须叠加原生客户端沙箱或人工逐步审批。
