# Personal AI OS 2.0 · 三层轻量核心与独立侧边治理蓝图

> **定位声明**：本仓库是一份**轻量级个人 AI 研发工作区架构蓝图与可复刻模板**（Architecture Blueprint & Starter Templates），**不是**重型 Agent（智能体）替代框架、后台调度平台或容器编排系统。
> 核心理念：**三层轻量核心 + 独立侧边治理包（Sidecar `governance/`）+ Orca 原生运行态 + 统一 `exit_codes.json` 单一真值源 + 多 Agent 参谋长范式**。微观代码推理 100% 留给原生编码客户端，外层仅做确定性装配、毫秒级无状态门禁与可拔除只读治理。

---

## 架构全景图

![Personal AI OS Architecture](diagrams/architecture.svg)

> 交互式活文档画布见 [diagrams/architecture-workbench.canvas](diagrams/architecture-workbench.canvas)（标准 JSON Canvas 格式，支持 Obsidian 直接打开）。

---

## 多 Agent 参谋长体系（当前参考基线，不限固定数量）

以 `chief-of-staff`（参谋长）为统一总控入口，下方专职 Agent 池按业务域与演进需要**动态扩展或收口**（不预设硬性数量上限）；以下为当前编码与知识工作流的参考基线：

| 角色 | 类型 | 职责与执行边界 |
| --- | --- | --- |
| **`chief-of-staff`** | 主控参谋长（Layer 3） | 遵循 Poteto 范式：面向人类对齐意图、收敛方案与计划，动态分批派发 Subagent / Orca Worker 并通过机器门禁把关合并；**严禁直接修改业务源码与测试**。 |
| **`coder`** | 写路径执行者（Layer 2） | 全栈功能实现与评审返修；按 Red→Green TDD（测试驱动开发）垂直切片落地，按需通过 `aihub brief --skill` 挂接栈技能。 |
| **`code-reviewer`** | 唯一研发只读评估基座（Layer 2） | 默认单叶子执行 Spec（需求规格）+ Standards（编码规范）双轴评审；按需动态挂载 `--skill code-audit`（结合 **`ub-mode` 三 CLI：`dryer` 查重 / `crapper` 复杂度覆盖热点 / `mutator` 隔离变异测试** 与 `run_ub_diff.py` 做深度体检与反例猎手）或 `--skill live-verify-gate`（无 Mock 实机验真）。 |
| **`content-distiller`** | 多媒介知识沉淀执行者（Layer 2） | 统一拆解书籍、视频、长文与剪藏，遵循 Three-Zone Vault 写前门禁沉淀至 `~/ws/localStore/`。 |
| **`janitor`** | 后台只读打杂（Layer 2） | `janitor_agent.py` + `janitor_jobs/` 驱动低频定时整理（剪藏摘要、周报、上游雷达）；严格只读业务仓，产物单向投递至 `dailyStore/` 收件区或 `~/ws/scratch/`，绝不自动改代码。 |

---

## 6 个自研 CLI 与按需体检工具

核心自研 CLI 统一遵循 `--json` 确定性契约与 `exit_codes.json`（5 个 `~/.local/bin/` CLI + 1 个侧边 `governance` CLI；另有 Layer 2 只读控制台 `harness-console` 与 `ub-mode` 第三方体检三 CLI `dryer` / `crapper` / `mutator`）：

| CLI | 所在层 | 核心职责 |
| --- | --- | --- |
| **`aihub`** | Layer 1 | 多端 Skill / Agent / MCP 同步（`sync`）、外部收编（`import`）、健康体检（`doctor`）、全景索引（`manifest`）、契约派单编译（`brief`）、知识库写前门禁（`vault`）与只读审计（`audit`）。 |
| **`ai-context`** | Layer 1 | 跨 Worktree 自动溯源主仓，按当前目录与任务查询有序、限量冷启动上下文，替代全盘递归扫描。 |
| **`ai-memory`** | Layer 1 | 任务结束高信号记忆复盘与候选审查（`importance >= 4`），隔离日常对话与核心规则写权限。 |
| **`mcp-call`** | Layer 1 | 低频外部 MCP 按需单次拉起与调用桥接（`servers` / `tools` / `call`），避免常驻进程撑爆上下文。 |
| **`ai-html`** | Layer 1 | 指定里程碑节点的只读 HTML 可视化报告生成器。 |
| **`governance`** | 侧边独立包 | 独立只读侧边治理 CLI（`python3 -m governance diagnose / docs-check`），负责退出码归一化、三道熔断器、五层纠偏分流与文档周更防脱节体检。 |

---

## 锁死「永不突变重型」的 4 条硬红线

1. **动态双轨、日常零拦截**：常规单会话任务保持原生 Agent 直跑，不强插必经外部 Planner（规划器）或重型编排引擎；仅在跨边界、多模块并行、独立评审或高风险改动时按需切入参谋长编排与机器门禁。
2. **核心极薄 + 治理侧边解耦**：`capabilities/scripts/` 严禁 `import governance`，严禁新建后台常驻调度守护进程或数据库；`governance/` 作为独立只读侧边包，可随时黑盒拔除而不影响三层核心运行。
3. **单一真值源与 Git 原子回退**：所有门禁退出码统一对齐 `exit_codes.json`；任何治理规则或策略升级必须落在单次独立 Git 提交，回滚即标准 `git revert`，外部副作用永远走 HITL（人在回路）。
4. **安全边界诚实**：`scope_guard` / `git_guard` / `receipt_check` 属于**本地仓级防误操作与事后审计护栏，不等同于 OS（操作系统）强隔离沙箱**——无法隔离仓外文件读写、凭证读取或外网请求；未过独立隔离验证前，严禁无人值守自动修改业务仓或自动合入主干。

---

## 目录索引

```text
personal-ai-os/
├── README.md                                          # 本文件：全景总览、多 Agent 参谋长、CLI 与快速上手
├── LICENSE                                            # MIT License
├── .githooks/
│   └── pre-push                                       # 推送前通用脱敏防呆门禁（支持本机私有黑名单）
├── diagrams/
│   ├── architecture.svg                               # 宽屏矢量架构全景图（深浅色自适应）
│   └── architecture-workbench.canvas                  # JSON Canvas 活文档工作台（三层 + 侧边治理 + 熔断流）
├── docs/                                              # 最新架构蓝图分册（只读脱敏派生）
│   ├── 00-architecture-overview.md                    # 00 · 三层核心 + 侧边治理 SPI + Orca 运行态总览
│   ├── 01-layer1-asset-block.md                       # 01 · Layer 1 静态资产块（0 执行态与 exit_codes.json）
│   ├── 02-layer2-execution-block.md                   # 02 · Layer 2 执行宿主、毫秒级无状态门禁与 janitor
│   ├── 03-layer3-chief-of-staff-and-orchestration.md  # 03 · Layer 3 参谋长总控与动态分批编排（退役状态机）
│   └── 04-sidecar-governance-and-exit-codes.md        # 04 · 独立侧边治理包、三道熔断器、五层纠偏与 docs-check
├── bootstrap/                                         # 跨机声明式复刻脚手架（Homebrew + sops/age）
│   ├── README.md                                      # 新机初始化指南、三步复刻与 5 步验收门禁
│   ├── Brewfile                                       # 精简核心 CLI 与桌面 Cask 清单
│   ├── bootstrap.sh                                   # 声明式、幂等、分步、防覆盖初始化脚本
│   ├── workspace.yaml.template                        # 无硬编码用户名的工作区声明模板
│   ├── secrets-sync.sh                                # 零明文回显的 600 权限密钥同步脚本
│   └── lock.json.example                              # 多仓同步版本锁占位模板
└── templates/                                         # 最小可复制静态样例
    ├── AGENTS.md.example                              # ≤ 2 KB 全局薄路由入口模板
    ├── exit_codes.example.json                        # 统一退出码单一真值源模板
    ├── contract.coding.json                           # 同源 9 键编码派单契约模板
    ├── contract.readonly.json                         # 同源 9 键只读评审契约模板
    ├── ast-grep-rule.example.yml                      # warning -> error 灰度规则示例
    └── pre-commit.budget.example                      # 基于 Git index 的规范预算 pre-commit 门禁模板
```

---

## 快速上手路径

### 1. 按顺序通读架构蓝图（10 分钟）
- [00 · 架构总览（三层核心 + 侧边治理 + Orca 运行态）](docs/00-architecture-overview.md)
- [01 · Layer 1 静态资产块（0 执行态与 `exit_codes.json`）](docs/01-layer1-asset-block.md)
- [02 · Layer 2 执行宿主、毫秒级无状态门禁与 `janitor`](docs/02-layer2-execution-block.md)
- [03 · Layer 3 参谋长总控与动态分批编排](docs/03-layer3-chief-of-staff-and-orchestration.md)
- [04 · 独立侧边治理包、三道熔断器与五层纠偏](docs/04-sidecar-governance-and-exit-codes.md)

### 2. 启用推送前脱敏防呆门禁
```bash
git config core.hooksPath .githooks
# 可选：在本机创建私有黑名单词表（绝不入 Git），每行一个敏感词
mkdir -p "$HOME/.config/ai-os-export"
```

### 3. 基于模板初始化你的私有工作区
1. 复制并定制 [bootstrap/workspace.yaml.template](bootstrap/workspace.yaml.template) 与 [bootstrap/Brewfile](bootstrap/Brewfile)；
2. 先以零修改预览模式试跑：
   ```bash
   ./bootstrap/bootstrap.sh --help
   ./bootstrap/bootstrap.sh --dry-run --workspace --tools
   ```
3. 将 [templates/AGENTS.md.example](templates/AGENTS.md.example) 精简定制为你的全局薄路由入口（严格控制在 `≤ 2 KB`）；
4. 复制 [templates/exit_codes.example.json](templates/exit_codes.example.json) 作为本机门禁与侧边治理包共用的退出码单一真值源；
5. 跨边界派单或独立评审时，复制 [templates/contract.coding.json](templates/contract.coding.json) 或 [templates/contract.readonly.json](templates/contract.readonly.json) 作为派单与 `scope_guard` 同源契约；
6. 当同类工程痛点真实重复 `≥ 2` 次时，参考 [templates/ast-grep-rule.example.yml](templates/ast-grep-rule.example.yml) 以 `warning -> error` 灰度方式固化为确定性规则。

---

## License

本项目采用 [MIT License](LICENSE) 开源。
