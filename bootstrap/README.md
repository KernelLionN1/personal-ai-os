# 跨机声明式复刻脚手架（AI Workspace Bootstrap）

本目录提供一套**声明式、幂等、可复现**的 macOS 工作区初始化模板，只复刻主力研发与 AI 工具链，确保新机在 15 分钟内完成环境就绪并通过 5 步验收门禁。

## 目录结构

```text
bootstrap/
├── Brewfile                 # 精简核心 CLI（命令行界面）与桌面 Cask 清单
├── bootstrap.sh             # 幂等分步初始化与验收脚本（默认 --help，防误覆盖）
├── lock.json.example        # 多仓同步版本锁占位模板（复制为 lock.json 后填入私有 SHA）
├── workspace.yaml.template  # 使用 __HOME__ 占位符的工作区声明模板
├── .sops.yaml.template      # sops + age 密文加密规则模板
├── secrets-sync.sh          # 零明文回显的 600 权限密钥同步脚本
└── README.md                # 本文档
```

---

## 1. 主力工具清单与精简原则

### 纳入复刻的主力清单

| 类别 | 供给方式 | 清单 |
| --- | --- | --- |
| 核心 CLI | `Brewfile` (`homebrew/core`) | `uv`、`ripgrep`、`fd`、`ast-grep`、`git-delta`、`lazygit`、`tmux`、`zellij`、`yazi`、`starship`、`rtk`、`poppler`、`pyenv`、`goenv`、`sops`、`age` |
| 核心桌面/CLI Cask | `Brewfile` (`homebrew/cask`) | `ghostty`、`orbstack`、`obsidian`、`antigravity-cli`（可选 `cursor`） |
| Node 单一供给 | `nvm` + `~/.local/bin` 软链 | Node v24（统一经 `~/.local/bin/{node,npm,npx}` 暴露给非交互式/GUI 进程） |
| Python 运行时 | `uv python install` | Python 3.11+ |
| Node 全局工具 | `npm install -g` | `@openai/codex`（按需追加团队协作 CLI） |
| 非 Brewfile 独立客户端 | 官方安装器 / 专用 Tap | Antigravity Desktop（`cask antigravity` 或官网）、Claude Code（`cask claude-code` 或官网）、Codex（走 `npm -g`，不与 `cask codex` 双装）、Orca（`brew tap stablyai/orca && brew install --cask stablyai/orca/orca`，**注意官方 `homebrew/cask` 的 `orca` 是 Plotly 图表工具，不要误装**） |

---

## 2. 嵌套 Git 交付策略（避免损坏的嵌套 `.git`）

**原则**：顶层 `~/ws/env` **不初始化为包含子仓库的巨型 Git 仓库**，防止嵌套 `.git` 冲突、误提交运行日志或私钥。

| 路径 | Git 策略 | 同步方式 |
| --- | --- | --- |
| `~/ws/env/`（含 `bootstrap/`、`workspace.yaml`、`logs/`、`sandbox/`） | 非巨型父仓（`bootstrap/` 独立管理）；`workspace.yaml` 由 `bootstrap.sh --workspace` 从模板渲染 | 拷贝或克隆 `bootstrap/` 到新机并执行 `--workspace` |
| `~/ws/env/capabilities/` | **独立私有 Git 仓库**（Skill / Agent / MCP 契约） | 新机直接 `git clone <private-capabilities-repo> "$HOME/ws/env/capabilities"`，随后执行 `aihub sync` |
| `~/ws/env/projects/` | **独立私有 Git 仓库**（项目级共享上下文与工厂脚本） | 新机直接 `git clone <private-projects-repo> "$HOME/ws/env/projects"` |
| `~/ws/localStore/llm_wiki/` | **独立私有 Git 仓库**（长期知识库） | 新机直接 `git clone <private-llm-wiki-repo> "$HOME/ws/localStore/llm_wiki"` |
| `~/ws/project/<your-repo>` | 各业务项目独立 Git 仓库 | 按需 `git clone` 到 `workspace.yaml` 注册路径 |

---

## 3. 未入库关键本地资产的受控备份与恢复

### 3.1 项目级工厂工具（`~/ws/env/projects/example-app/factory`）

若尚未纳入独立私有 `projects/` 仓，可通过加密归档单独迁移：

- **旧机打包（权限 `600`）**：
  ```bash
  mkdir -p "$HOME/ws/env/capabilities/local/backups"
  chmod 700 "$HOME/ws/env/capabilities/local/backups"
  tar -czf "$HOME/ws/env/capabilities/local/backups/example-app-factory.tar.gz" \
    -C "$HOME/ws/env/projects/example-app" factory
  chmod 600 "$HOME/ws/env/capabilities/local/backups/example-app-factory.tar.gz"
  ```
- **新机恢复（供主仓与所有 Orca Worktree 共用）**：
  ```bash
  mkdir -p "$HOME/ws/env/projects/example-app"
  tar -xzf example-app-factory.tar.gz -C "$HOME/ws/env/projects/example-app"
  ls -la "$HOME/ws/env/projects/example-app/factory"
  ```

### 3.2 跨端 Git 防护 Hook（钩子）宿主配置

- 护栏脚本真源统一收口至 `~/ws/env/capabilities/scripts/hooks/git_guard.py`（随 `capabilities` 仓库同步）；
- 新机恢复宿主配置（如 `~/.gemini/config/hooks.json` 与 `~/.claude/settings.json`）后，确认其中不包含旧机硬编码用户名路径且具备 `[ -f ]` 存在性兜底。

---

## 4. 密钥与私有状态迁移规范（默认 `sops + age`，可无痛切 1Password）

1. **受控密钥文件（权限 `600`，永不入普通 Git）**：
   - `~/ws/env/capabilities/mcp/local-servers.json` 与 `~/ws/env/capabilities/local/mcp-overrides.json`。
   - **默认 `sops + age` 同步流程**（零订阅、纯离线，严格属于运维层，不接入日常 AI Skill/MCP）：
     ```bash
     # 1) 安装 sops 与 age（已写入 Brewfile）
     brew install sops age

     # 2) 旧机初始化（生成 ~/.config/sops/age/keys.txt [600] 并渲染 .sops.yaml）
     #    将 keys.txt 中的 AGE-SECRET-KEY-... 一行备份进系统密码管理器
     ~/ws/env/bootstrap/secrets-sync.sh --init-key
     ~/ws/env/bootstrap/secrets-sync.sh --encrypt     # 产出密文 bootstrap/secrets/*.enc.json

     # 3) 新机还原（先从密码管理器恢复 ~/.config/sops/age/keys.txt 并 chmod 600）
     ~/ws/env/bootstrap/secrets-sync.sh --decrypt     # 零明文回显还原为 600 本地 JSON
     ```
   - **未来平滑切 1Password**：下游只消费 `600` 本地 JSON，切换时仅需把 `--decrypt` 替换为 `op inject`。
2. **OAuth 登录态一律新机重登**：
   - 编码客户端、Obsidian、GitHub CLI / SSH Key 等全部在新机重新授权登录。
3. **严禁搬运的瞬态状态**：
   - 不拷贝浏览器/Electron 缓存（`~/Library/Caches`、`~/Library/Application Support/*/Cache*`）
   - 不拷贝本地 SQLite 会话/索引库与临时日志（`~/ws/env/logs`）
   - 不拷贝旧机 `node_modules`、`.venv`、Homebrew Cellar。

---

## 5. 新机「左 → 中 → 右」三步复刻契约与 5 步验收门禁

```bash
# 0. 先预览（零修改）
"$HOME/ws/env/bootstrap/bootstrap.sh" --help
"$HOME/ws/env/bootstrap/bootstrap.sh" --dry-run --workspace --tools

# Step 1 · 锁定底座与中间桥接器（Workspace / Tools / capabilities）
"$HOME/ws/env/bootstrap/bootstrap.sh" --workspace --tools
git clone <private-capabilities-repo> "$HOME/ws/env/capabilities"

# Step 2 · 连接「左 → 中」（按需恢复外部第三方源码 CLI 至 ~/ws/env/upstream/cli/）

# Step 3 · 连接「中 → 右」（恢复项目仓、知识仓，解密私有凭证并装配四端）
git clone <private-projects-repo> "$HOME/ws/env/projects"
git clone <private-llm-wiki-repo> "$HOME/ws/localStore/llm_wiki"
"$HOME/ws/env/bootstrap/secrets-sync.sh" --decrypt
aihub install && aihub sync && aihub manifest --check

# 独立硬门禁验收
"$HOME/ws/env/bootstrap/bootstrap.sh" --verify
```

> 覆盖保护说明：任何已有文件在被覆盖前都会自动备份到 `$HOME/ws/env/capabilities/local/backups/bootstrap-<timestamp>/`（目录权限 `700`，文件权限 `600`）；若目标文件不是由本模板托管的个人配置，脚本会明确报冲突并中止，除非显式传入 `--adopt-existing`。

### 新机 5 步验收门禁

1. **环境变量与三 Shell 一致性**：`AI_WORKSPACE` 与 `AI_CAPABILITY_HOME` 正确；`zsh -c`、`zsh -lc`、`zsh -ilc` 三种模式下 `node` 均指向 `~/.local/bin/node`（nvm v24）且 `python3` 为 3.11+。
2. **工具链就绪**：`brew bundle check --file="$HOME/ws/env/bootstrap/Brewfile"` 通过；核心 CLI 均可用。
3. **资产健康**：`aihub doctor` 全绿无报错。
4. **MCP 脱敏可用**：`mcp-call servers` 列出预期服务，且全程无任何明文 API Key / Token 输出。
5. **二次运行零漂移**：执行 `bootstrap.sh --verify` 通过，且重复执行 `--workspace` 产生 0 次文件修改与 0 次额外备份。
