<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 00 · 三层全景与架构基线

> **本册定位**：Personal AI OS 2.0 的架构总纲与红线基线。实时版本锁统一查阅 `~/ws/env/bootstrap/lock.json`，实时技能/工具清单统一查阅 `~/ws/env/MANIFEST.md`，运行期只读状态聚合统一打开 `harness-console`（`http://127.0.0.1:8787`）；本册与配套图表**不写死动态提交 SHA（安全散列算法）与 Skill（技能）总数**。
> - 架构全景图：[三层轻量架构全景图](../diagrams/architecture.svg) · 快速上手入口：[README](../README.md)

---

## 一、三层单向依赖全景

![Personal AI OS 2.0 三层轻量架构全景图](../diagrams/architecture.svg)

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ Layer 3 · 编译调度层（Compiled Dispatch Layer，纯逻辑组合协议，0 新子系统包）  │
│  仅组合现役：aihub brief --contract --inline-rules [--thin] + Orca + ai-flow  │
│              + scope_guard.py --contract                                     │
│  ★ 日常常规任务（示意 ~90%）完全绕过本层，原生 Agent 直跑、零新增步骤          │
│  ★ 跨边界/多票/探索固化（示意 ~10%）按需启用；单票手动触发，多票才启 ai-flow   │
└───────────────────────────────────────┬──────────────────────────────────────┘
                                        │  单向派发与契约验真（不接管微观推理）
                                        ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ Layer 2 · 执行块（Execution Block，原生宿主 + 事后确定性门禁）                │
│  Codex / Claude Code / Cursor / Antigravity · Orca · ai-flow (唯一多票状态)   │
│  事前：git_guard.py（全局唯一真源，Fail-Closed）· 轨道 B 非阻塞 Stop 轻提醒   │
│  事后：scope_guard / pre_review_check / verify_router + with_live_service     │
│        + run_ub_diff + receipt_check（--expect-audit/--expect-live）+ 仓门禁  │
│  只读观测：Go 单二进制 harness-console (127.0.0.1:8787，纯投影 + obsidian://) │
└───────────────────────────────────────┬──────────────────────────────────────┘
                                        │  仅通过确定性 CLI (--json) 单向消费
                                        │  （AST 单测 test_layer_boundary 锁死 0 反向依赖）
                                        ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ Layer 1 · 资产块（Asset Block，静态真源 + 0 执行态 + 确定性查询/写门禁）       │
│  capabilities/{skills,agents,rules,mcp,scripts} · upstream/cli · localStore  │
│  对外 CLI：aihub (sync/doctor/brief/vault/audit) · ai-context · mcp-call     │
└──────────────────────────────────────────────────────────────────────────────┘
```

- **核心本质**：**轻量 Harness（运行约束壳） = 静态资产确定性引用层 + 跨边界薄门禁**。不做重型 Agent（智能体）替代框架，不建后台常驻调度器或数据库，把微观代码推理 100% 留给原生编码端，只在外层做确定性装配与机器验真。
- **分册导航**：[01 · Layer 1 资产块（静态真源与确定性查询）](01-layer1-asset-block.md) · [02 · Layer 2 执行块（原生宿主与确定性门禁）](02-layer2-execution-block.md) · [03 · Layer 3 编译调度层与轻量演进闭环](03-layer3-compiled-dispatch.md)。

---

## 二、「确定性 CLI 封装」vs「保留 LLM 语义判断」切分

| 能力域 | 归属机制 | 工程理由 |
| --- | --- | --- |
| 角色门禁、按需规则装配与冷启动上下文 | **100% CLI（命令行界面）确定性** | `aihub brief --inline-rules`（已预加载原生角色会话可显式加 `--thin` 防角色模板重复注入，详规则见 [03 册](03-layer3-compiled-dispatch.md)）与 `ai-context --json` 消除模型漏读规范与全盘递归扫描。 |
| 代码依赖、静态规则与 AST（抽象语法树）变换 | **100% CLI 确定性** | 强制走 `facts_query.py`、`pre_review_check.py`（含 `ast-grep` 与 `dryer`）与业务仓 `affected_tests verify`；`ctrim`（基于 Python 标准库 `ast` + `tokenize`）作为按需专项注释/docstring（文档字符串）治理工具使用。 |
| 交付越界、变更面路由与回执验真 | **100% CLI 确定性** | `scope_guard.py`、`verify_router.py`（四档分档与模型槽位解析）、`receipt_check.py --fail-on-block`（`NO_GO`/`CONDITIONAL_GO`/`FINDINGS` 统一阻断 + `--expect-audit`/`--expect-live` 受信报告附检）与 `aihub vault check-write` 机械裁决，不信模型自述。 |
| 需求质疑、模块设计与 TDD（测试驱动开发） | **保留 LLM（大语言模型）语义判断** | 模糊意图消歧、模块边界设计与异常边界测试不可硬编码替代。 |
| 开放式 Skill 选型与深层代码评审 | **CLI 窄化 + LLM 终判** | CLI 先收窄候选集或跑 3 秒机械预检，LLM 仅做最终语义裁决。 |

---

## 三、锁死「永不突变重型」的 4 条硬红线与已砍除项

### 3.1 4 条不可妥协的硬红线
1. **日常直跑零拦截**：普通单会话任务必须保持原生 Agent 直跑，严禁强插必经外部 Planner（规划器）/ Compiler（编译器）转译层。
2. **零新子系统包**：`capabilities/scripts/` 下禁止新建 `prompt_compiler/`、`digital_twin/`、`transport/`、`sandbox/` 等业务包、常驻守护进程或数据库；能用既有模块 `< 50` 行扩展或 1 个 `ast-grep` YAML（数据序列化格式）规则解决的，禁止新建顶层脚本。
3. **Git 替代封存与算分**：除现役 `ai-flow` 状态与证据链外，严禁新增多层持久化哈希信封（`discovery/plan/proposal/approval.json`）、固定次数 `Shadow Mode（影子模式）` 遥测后台或主观打分器；没有真实重复痛点（`≥ 2` 次）与正反例，禁止新增模块或门禁。
4. **安全边界诚实**：`scope_guard` / `git_guard` / `receipt_check` 是本地仓级防误操作与事后审计护栏，**不等同于 OS（操作系统）强隔离沙箱**——无法隔离仓外文件读写、凭证读取或外网请求；未过独立隔离验证前，严禁双机无人值守自动改业务仓或自动合入主干。

### 3.2 已明确砍除的重型膨胀项（不再实施）
- 不自建多模块大单体调度平台、`SQLite WAL + asyncio + launchd` 调度守护进程、A2A（智能体间协议）/ ACP 网络服务端或 `Lima + gVisor` 容器沙箱。
- 不引入重型替代运行时（`OpenHands` / `SWE-agent` / `ruflo`）与 `OpenRewrite`；不做全量 Benchmark（基准测试）或全矩阵 Skill 消融实验。
- 统一使用 `~/ws/env/projects/` 承载跨 Worktree（工作树）共享的项目静态资产与工厂工具。

---

## 四、物理目录蓝图（分区 A–E）与跨仓防脑裂

> 采用「**分区 A–E**」描述物理磁盘分区，与逻辑分层 `Layer 1–3` 严格解耦，避免编号混淆；遵循四条划分原则：**可复刻资产与瞬态产物分离、团队正式需求入业务 Git、重型原物料与纯文本笔记分离、敏感凭据独立隔离**。

```text
~/ws/
├── env/                                     # 【分区 A】Home Repo（$AI_WORKSPACE · 全部受控复刻）
│   ├── capabilities/                        #   [Git A] Skills / Agents / Rules / MCP / Scripts / 单测
│   │   └── scripts/
│   │       ├── 资产侧：aihub / aihub_core / context_loader / mcp-call / memory_review（AST 禁 import 执行侧）
│   │       └── 执行侧：ai_flow / receipt_check / verify_router / with_live_service / run_ub_diff / hooks/{git_guard,track_b_stop_reminder}
│   ├── projects/                            #   [Git D] 项目级共享资产唯一真源（不含大体积 archive）
│   │   ├── _shared/                         #     跨项目冷启动导航与只读控制台源码（harness-console）
│   │   └── <your-repo>/                     #     context / factory (facts_query, pre_review_check, ctrim, scope_guard) / summaries
│   ├── upstream/cli/                        #   第三方源码 CLI（如 ub-mode），经 wrapper 暴露至 ~/.local/bin/
│   ├── bootstrap/                           #   [Git C] Brewfile + bootstrap.sh + lock.json + secrets/*.enc.json
│   ├── workspace.yaml                       #   本机模板渲染生成（无硬编码用户名）
│   └── MANIFEST.md                          #   aihub manifest 原子生成（实时真源索引，不手改）
│
├── project/<your-repo>/                     # 【分区 B】业务工程仓（团队协作真源）
│   ├── docs/{requirements,specs,ai-context}/#   [入业务 Git] 正式需求、ADR（架构决策记录）与仓库红线
│   └── .ai/{work,runs}/                     #   [业务仓 .gitignore] 在途工作包与运行证据（不跨机复刻）
│
├── localStore/                              # 【分区 C1】知识大仓库（Obsidian Vault）
│   ├── dailyStore/                          #   人类主写区（拆书/剪藏/工作流/精读，防 Agent 静默覆写）
│   ├── glossary/                            #   跨项目轻量术语表
│   └── llm_wiki/                            #   [Git B] Agent 主写、人类只读长期知识库（写前过 vault check-write）
├── media/{books,videos,audio,papers}/       # 【分区 C2】重型原物料（PDF/视频/音频，不进 Vault 与 Git）
│
├── scratch/{temp,explore,flows,handoff,logs}/ # 【分区 D1】全局瞬态与探索沙箱（随时可 rm -rf，含 hook_audit.jsonl）
├── AI/orca/                                 # 【分区 D2】Orca 托管活跃 Worktree（工作树，用完即删，新机零复刻）
└── secrets/{accounts,certs}/                # 【分区 E】本机高敏私有状态（0700/0600，绝不入普通 Git）
```

### 跨仓唯一性裁决（防脑裂）
- **Factory 路径**：唯一裁决者为 `workspace_lib.resolve_project_factory_dir`；若业务仓残留旧 `.ai/factory`，直接报 `SPLIT_BRAIN_DETECTED` 非零退出。
- **Git 防护 Hook（钩子）**：唯一真源为 `capabilities/scripts/hooks/git_guard.py`，严禁在业务仓或工厂目录保留重复副本。

---

## 五、双机（主控机 + 常驻副机）vs 单机运行策略

- **双机模式（主控机 + 常驻副机跑长任务/非编码分身）**：
  1. 将多仓远端切换至双机可达的私有 Git 远端，并启用 `sops + age` 密文同步；
  2. 副机配置永不休眠 + Tailscale/SSH + `Orca --on`；
  3. 非编码与拆书产物经 Obsidian Sync / Syncthing 单向投递至 `dailyStore/` 收件区或 `~/ws/scratch/flows/`，由主控机人工审阅归档；
  4. **安全声明**：未通过独立隔离验证前，副机仅允许跑只读探索、拆书与离线体检，严禁无人值守改业务仓主干。
- **单机模式**：
  - 同一套架构 100% 通用：编码分身用 **Orca 独立 Worktree**，非编码落 **`~/ws/scratch/{flows,explore}/`**，长任务用 `ai-flow`（断点续跑）+ `caffeinate -i` 防休眠，并发上限压至 **1**。

---

## 六、后续升级触发条件（缺实测证据一律不做）

| 被延后 / 砍除的增强项 | 明确升级触发条件（缺证据一律不动） |
| --- | --- |
| **独立物理拆仓 `~/ws/env/harness/`** | 执行侧出现第 2 个独立仓库消费者，或发布节奏与 `capabilities` 产生实际冲突。 |
| **Runtime（运行时）队列 / SQLite / 守护进程** | 连续 2 周出现多任务并发恢复或队列争抢，手工 SSH + `ai-flow` 文件锁无法支撑。 |
| **OS 强隔离沙箱（`Lima` + `gVisor`）** | 需无人值守执行陌生外部仓库/不可信脚本，或实测出现原生沙箱越权逃逸。 |
| **A2A 网络桥接或外部调度 API** | 出现 Orca 与本地 CLI 均无法满足的独立外部消费者需要调用本机能力。 |
| **通用 `Recipe Registry` / Skill 消融实验** | 真实落地第 2–3 个共享脚手架的 AST/CST 配方；或拟删高频争议 Skill 仅靠体检无法裁决。 |
