<!-- Read-only sanitized public export derived from the architecture baseline. -->

# 04 · 上下文治理与本地体检手册

> **本册定位**：沉淀个人 AI OS（Personal AI OS）的多 Agent（智能体）上下文治理 SOP（标准作业程序）、确定性护栏下沉清单、本地一键体检脚本与 10 项人工核对清单，用于防止上下文腐化（Context Rot）、规则膨胀、多端 Skill（技能）冲突与过度防御（Over-fencing）。
> - 总览入口：[00 · 三层全景与架构基线](00-architecture-overview.md) · 上一册：[03 · Layer 3 编译调度层与轻量演进闭环](03-layer3-compiled-dispatch.md) · 配套模板：[pre-commit.budget.example](../templates/pre-commit.budget.example)

---

## 一、规范分层架构与预算控制

将规范文件按作用域拆分为三层并设定硬性行数与字节上限，避免根目录规范无限膨胀，且明确「Home Repo（个人归属仓）只放跨会话配置与导航，具体项目历史产物与凭据留回各自业务仓 `.ai/archive/`」：

```text
personal-ai-os-workspace/
├── AGENTS.md                  # [L1 根级不变量] 严格 <= 150 行且 <= 2048 B
├── capabilities/
│   └── rules/
│       └── <topic>.md         # [L2 专题按需规则] 单文件 <= 100 行，按需读取
└── <project-repo>/.ai/
    ├── runs/                  # [L3 运行态产物] 不入业务仓 Git
    └── archive/               # [冷区归档] 已完结 Spec（规格说明）与验证包，移出活跃检索路径
```

| 层级 | 应该写什么 | 严禁写什么 | 生命周期 |
| :--- | :--- | :--- | :--- |
| **L1 根级不变量** | 路由指针、真源路径、构建/测试/Lint 单行命令、全局架构红线 | 具体业务细节、代码风格细则、历史踩坑吐槽 | 随架构演进，低频变更 |
| **L2 专题/模块规则** | 领域分层约束、派发契约、外部工具边界与安全红线 | 跨模块重复拷贝、已被 Linter（静态代码检查器）覆盖的语法要求 | 随模块重构同步更新 |
| **L3 任务级 Spec** | 本次需求目标、接口契约、验收标准、涉及文件范围 | 全局规范重复拷贝、完整聊天记录 | 任务合并即销毁/归档 |

---

## 二、确定性下沉清单（从 Prompt 移交工具链）

凡是能用静态检查、格式化、Git Hook（钩子）或自动化测试拦截的规则，一律从 Prompt（提示词）和 `AGENTS.md` 中删除，改为 **工具报错 + Agent 自愈**：

| 原先写在 Prompt 里的负面禁令 | 下沉后的确定性工具 | Agent 获得的反馈方式 |
| :--- | :--- | :--- |
| 禁止跨层调用 / 循环依赖 | `import-linter` / `dependency-cruiser` / `ArchUnit` | 架构测试失败，输出违规模块与调用链 |
| 代码格式、缩进、未使用的导入、命名规范 | `Ruff` / `ESLint` / `Biome` / `Checkstyle` | Pre-commit 或本地 Lint 报错 / `--fix` 自动修复 |
| 禁止使用已废弃 API / 强制指定工具类 | `ast-grep` / `Semgrep` | CI（持续集成）精确指出违规代码行与替换建议 |
| 改动不能破坏已有流程 / 注意空指针和边界 | 单元测试 + 契约测试 + 类型检查（`mypy` / `tsc`） | 给出确切的断言失败堆栈 |
| 禁止规范膨胀 / 多端 Skill 冲突 / 误提交密钥 | Git `pre-commit`（读 Git index）+ `pre-push` 脱敏门禁 + `aihub doctor` | 提交或推送阶段直接阻断并给出精确路径 |

---

## 三、多 Agent 标准 Handoff（交接包）协议

多 Agent 协作（规划 → 编码 → Review）时，**禁止传递原始对话历史**，强制通过极简结构化文档交接：

```markdown
# Handoff: [TASK-ID] 任务简述

## 1. Current Goal（当前目标）
- 一句话说明本阶段要达成的唯一目标。

## 2. Decisions Locked（已锁定决策）
- 方案选型：...
- 排除项：本次不改动...

## 3. Touched Files（已变更文件）
- `path/to/file.py` — 变更说明

## 4. Verification Status（验证结果）
- [x] 单元测试通过
- [x] 静态检查通过
- [ ] 待下一阶段处理项

## 5. Open Risks & Next Action（未决风险与下一步）
- 风险：...
- 下一步：...
```

---

## 四、上下文垃圾回收（GC）与防腐化 SOP

1. **一任务一干净会话（Fresh Session）**：拆小任务粒度，完成即销毁当前会话，禁止带着数万 Token 的历史报错跨模块继续开发。
2. **规范写权限隔离**：禁止 Agent 自动把日常对话中的临时纠偏写入核心规范文件；只有反复出现且经人工确认的系统性经验，才提炼进仓库规范。
3. **基于 Git Index（暂存区）的 `pre-commit` 预算门禁**：直接参考 [templates/pre-commit.budget.example](../templates/pre-commit.budget.example)，使用 `git show :<path>` 与 `git ls-files --cached -z`（NUL 分隔、非 ASCII 路径保真）在提交前校验行数、字节预算与负面禁令密度，且缺失规范文件或无法读取 blob 时严格阻断，不静默跳过。
4. **外部宿主原生 Skill 所有权隔离**：对于由宿主客户端（如 Orca）随版本自动更新的内置 Skill，通过适配器的 `external_managed_skills` 白名单显式声明外部所有权——`doctor` 先检损坏符号链接（仍报 FAIL）再豁免有效外部目录，`import` 同样跳过该白名单防止误抢管。
5. **模型升级消融（Ablation）**：每次切换新一代主力模型或每隔 2 个迭代，对高密度规则做同模型前后对照消融实验，删掉「为弥补旧模型笨拙而写的微操指令」——效果不降即永久移除。

---

## 五、本地一键体检脚本（零依赖 Python）

在你的工作区根目录运行 `python3 audit_context.py .`（已排除第三方 Skill 的 `references/` 与历史 `backups/`，防止误扫）：

```python
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()

SPEC_NAMES = {"AGENTS.md", "CLAUDE.md", "CURSOR.md", ".cursorrules", "COPILOT.md"}
NEGATIVE_PATTERN = re.compile(
    r"(严禁|禁止|不要|切勿|绝对不能|千万别|\bNEVER\b|\bDO NOT\b|\bDON'T\b|\bMUST NOT\b|\bFORBIDDEN\b)",
    re.IGNORECASE,
)
GUARDRAIL_FILES = [
    ".githooks/pre-commit", ".pre-commit-config.yaml", "ruff.toml", "pyproject.toml",
    "eslint.config.js", ".eslintrc.json", "biome.json",
    "checkstyle.xml", "Makefile", ".github/workflows",
]
IGNORE_DIRS = {
    ".git", "node_modules", ".venv", "venv", "dist", "build", "__pycache__",
    "references", "backups",
}


def scan():
    print(f"🔍 正在体检目录: {ROOT}\n" + "=" * 50)
    spec_files = []

    for p in ROOT.rglob("*"):
        if any(part in IGNORE_DIRS for part in p.parts):
            continue
        if p.is_file() and (
            p.name in SPEC_NAMES
            or ("rules" in p.parts and p.suffix in {".md", ".mdc"})
        ):
            spec_files.append(p)

    print(f"\n[1] 规范文件体积与过度防御检测 (共发现 {len(spec_files)} 个):")
    if not spec_files:
        print("  ⚠️ 未发现标准 Agent 规范文件，建议至少建立 L1 根目录 AGENTS.md")
    for f in sorted(spec_files):
        rel = f.relative_to(ROOT)
        text = f.read_text(encoding="utf-8", errors="ignore")
        lines = text.splitlines()
        neg_hits = len(NEGATIVE_PATTERN.findall(text))
        is_root = len(rel.parts) == 1
        limit = 150 if is_root else 100

        status = "✅" if len(lines) <= limit else "❌ 超预算"
        fence_warn = " ⚠️ 负面禁令偏多(防过度防御)" if neg_hits >= 10 else ""
        print(
            f"  {status} {rel} | {len(lines)} 行 (上限 {limit}) | 负面禁令: {neg_hits} 处{fence_warn}"
        )

    print("\n[2] 临时任务/上下文堆积检测:")
    for candidate in [".agent", ".ai", "specs", "docs/specs", "workspaces"]:
        d = ROOT / candidate
        if d.exists() and d.is_dir():
            md_files = list(d.rglob("*.md"))
            flag = "⚠️ 建议清理或归档旧任务" if len(md_files) > 15 else "✅"
            print(f"  {flag} {candidate}/ 下存在 {len(md_files)} 个 Markdown 文件")

    print("\n[3] 确定性工具护栏检测:")
    found = [g for g in GUARDRAIL_FILES if (ROOT / g).exists()]
    if found:
        print(f"  ✅ 已检测到护栏配置: {', '.join(found)}")
    else:
        print("  ❌ 未检测到 Linter / Pre-commit / CI 护栏，可能存在用 Prompt 代替工具检查的情况")


if __name__ == "__main__":
    scan()
```

---

## 六、10 项人工体检清单

### A. L1/L2 规范分层与预算
- [ ] **1. 根目录规范文件控制在 150 行且 2048 B 以内**：只保留全局路由、目录拓扑、命令入口与核心红线。
- [ ] **2. 专题/子模块规则已下沉到对应目录**：单文件 ≤ 100 行，按需读取而非全部常驻。
- [ ] **3. 跨工具规范单源化且外部原生 Skill 不冲突**：`AGENTS.md` / `CLAUDE.md` / `GEMINI.md` 软链单源，宿主原生 Skill 走 `external_managed_skills` 白名单豁免。

### B. 防过度防御与确定性下沉
- [ ] **4. 剥离可用 Linter / 格式化工具拦截的规则**：从 Prompt 中删除命名、缩进、import 排序、类型检查等机械要求。
- [ ] **5. 清理情绪化或一次性的负面禁令**：单文件负面禁令 < 10 处，把防错改为正向架构边界或自动化测试。
- [ ] **6. 对高密度规则做同模型消融复测**：删掉过时的分步微操指令，确认当前主力模型依然稳定。

### C. 记忆、会话与交接协议
- [ ] **7. 隔离「长期记忆」与「核心规则」的写权限**：执行产物留 `.ai/runs/`，高信号教训经人工确认再沉淀，不自动改写核心规范。
- [ ] **8. 多 Agent 或跨阶段任务采用结构化 Handoff**：传递当前目标、已改文件、验证状态和未决风险，而非整段历史对话。

### D. 垃圾回收与防腐化
- [ ] **9. 归档或清理已完结的临时 Spec、验证包与中文冗余路径**：具体项目历史产物迁回业务仓 `.ai/archive/`，移出活跃 RAG（检索增强生成）与上下文检索路径。
- [ ] **10. 接入基于 Git Index 的自动化预算 `pre-commit` 门禁**：提交前自动校验行数/字节预算，倒逼「加一条新规则前先删一条旧规则」。
