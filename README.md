# Personal AI OS 2.0 · 轻量三层架构蓝图与模板

> **定位声明**：本仓库是一份**轻量级个人 AI 研发工作区架构蓝图与可复刻模板**（Architecture Blueprint & Starter Templates），**不是**重型 Agent（智能体）替代框架、后台调度平台或容器编排系统。
> 核心理念：**轻量 Harness（运行约束壳） = 静态资产确定性引用层 + 跨边界薄门禁**，把微观代码推理 100% 留给原生编码客户端，只在外层做确定性装配与机器验真。

---

## 架构全景图

![Personal AI OS 2.0 三层轻量架构全景图](diagrams/architecture.svg)

---

## 锁死「永不突变重型」的 4 条硬红线

1. **日常直跑零拦截**：约 90% 的日常单会话任务必须保持原生 Agent（智能体）直跑，严禁强插必经外部 Planner（规划器）或 Compiler（编译器）转译层。
2. **零新子系统包**：脚本目录禁止新建 `prompt_compiler/`、`digital_twin/`、`transport/`、`sandbox/` 等业务包、常驻守护进程或数据库；能用既有模块 `< 50` 行扩展或 1 条 `ast-grep` YAML（数据序列化格式）规则解决的，禁止新建顶层脚本。
3. **Git 替代封存与算分**：除多票状态机外，严禁新增多层持久化哈希信封、固定次数 `Shadow Mode（影子模式）` 遥测后台或主观打分器；没有真实重复痛点（`≥ 2` 次）与正反例，禁止新增模块或门禁。
4. **安全边界诚实**：`scope_guard` / `git_guard` / `receipt_check` 属于**本地仓级防误操作与事后审计护栏，不等同于 OS（操作系统）强隔离沙箱**——无法隔离仓外文件读写、凭证读取或外网请求；未过独立隔离验证前，严禁跨机无人值守自动修改业务仓或自动合入主干。

---

## 目录索引

```text
personal-ai-os/
├── README.md                          # 本文件：公开门面、4 条红线与快速上手路径
├── LICENSE                            # MIT License
├── .githooks/
│   └── pre-push                       # 推送前通用脱敏防呆门禁（支持本机自定义黑名单）
├── diagrams/
│   ├── architecture.svg               # 三层轻量架构全景图（GitHub 原生 SVG 渲染）
│   ├── architecture.excalidraw.md     # Excalidraw 矢量源文件（支持 Obsidian 二次编辑）
│   └── architecture-workbench.canvas  # Obsidian Canvas 活文档工作台（直链本仓 docs/ 与架构图）
├── docs/                              # 三层架构基线分册（只读脱敏派生）
│   ├── 00-architecture-overview.md    # 00 · 三层全景、CLI/LLM 切分、物理分区与升级条件
│   ├── 01-layer1-asset-block.md       # 01 · Layer 1 资产块（静态真源与确定性查询）
│   ├── 02-layer2-execution-block.md   # 02 · Layer 2 执行块（原生宿主与确定性门禁）
│   ├── 03-layer3-compiled-dispatch.md # 03 · Layer 3 编译调度层与轻量演进闭环
│   └── 04-context-governance-and-audit.md # 04 · 上下文治理 SOP、体检脚本与 10 项核对清单
├── bootstrap/                         # 跨机声明式复刻脚手架（Homebrew + sops/age）
│   ├── README.md                      # 新机初始化指南、三步复刻与 5 步验收门禁
│   ├── Brewfile                       # 精简核心 CLI（命令行界面）与桌面 Cask 清单
│   ├── bootstrap.sh                   # 声明式、幂等、分步、防覆盖初始化脚本
│   ├── workspace.yaml.template        # 无硬编码用户名的工作区声明模板
│   ├── .sops.yaml.template            # sops + age 密文加密规则模板
│   ├── secrets-sync.sh                # 零明文回显的 600 权限密钥同步脚本
│   └── lock.json.example              # 多仓同步版本锁占位模板
└── templates/                         # 最小可复制静态样例
    ├── AGENTS.md.example              # ≤ 2 KB 全局薄路由入口模板
    ├── contract.coding.json           # 同源 9 键编码派单契约模板
    ├── contract.readonly.json         # 同源 9 键只读评审契约模板
    ├── ast-grep-rule.example.yml      # warning -> error 灰度规则示例
    └── pre-commit.budget.example      # 基于 Git index 的规范预算 pre-commit 门禁模板
```

---

## 快速上手路径

### 1. 通读三层架构蓝图（10 分钟）
按顺序阅读：
- [00 · 三层全景与架构基线](docs/00-architecture-overview.md)
- [01 · Layer 1 资产块（静态真源与确定性查询）](docs/01-layer1-asset-block.md)
- [02 · Layer 2 执行块（原生宿主与确定性门禁）](docs/02-layer2-execution-block.md)
- [03 · Layer 3 编译调度层与轻量演进闭环](docs/03-layer3-compiled-dispatch.md)
- [04 · 上下文治理与本地体检手册](docs/04-context-governance-and-audit.md)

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
4. 跨边界派单或独立评审时，复制 [templates/contract.coding.json](templates/contract.coding.json) 或 [templates/contract.readonly.json](templates/contract.readonly.json) 作为派单与验真同源契约；
5. 当同类工程痛点真实重复 `≥ 2` 次时，参考 [templates/ast-grep-rule.example.yml](templates/ast-grep-rule.example.yml) 以 `warning -> error` 灰度方式固化为确定性规则。

---

## License

本项目采用 [MIT License](LICENSE) 开源。
