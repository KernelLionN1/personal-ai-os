#!/usr/bin/env bash
set -euo pipefail

# 声明式、幂等、分步、防覆盖工作区初始化脚本
# 严禁硬编码个人用户名，所有路径均基于 $HOME 与脚本所在目录推导。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BREWFILE="$SCRIPT_DIR/Brewfile"
WORKSPACE_TEMPLATE="$SCRIPT_DIR/workspace.yaml.template"
ZSH_TEMPLATE_DIR="$SCRIPT_DIR/zsh"

MANAGED_MARKER="# Managed by ai-workspace bootstrap"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="$HOME/ws/env/capabilities/local/backups"
BACKUP_DIR="$BACKUP_ROOT/bootstrap-$TIMESTAMP"
BACKUP_CREATED=0

DRY_RUN=0
ADOPT_EXISTING=0
DO_CHECK=0
DO_SHELL=0
DO_WORKSPACE=0
DO_TOOLS=0
DO_VERIFY=0

# --- Logging helpers ---
log_info()  { printf '[INFO] %s\n' "$*"; }
log_ok()    { printf '[OK]   %s\n' "$*"; }
log_warn()  { printf '[WARN] %s\n' "$*"; }
log_err()   { printf '[ERR]  %s\n' "$*" >&2; }
log_dry()   { printf '[DRY]  %s\n' "$*"; }

usage() {
  cat <<'EOF'
Usage: bootstrap.sh [OPTIONS]

Declarative, idempotent AI workspace bootstrap script.
Running without arguments prints this help and makes NO changes.

Actions (can be combined):
  --shell             Deploy clean ~/.zshenv, ~/.zprofile, ~/.zshrc from templates (if present)
  --workspace         Render ~/ws/env/workspace.yaml from template and create base dirs
  --tools             Install Brewfile packages, Node(nvm v24), Python(uv), npm global tools
  --check             Read-only environment & readiness inspection
  --verify            Full verification (env, 3-shell node/python3, aihub, mcp-call, zero-drift)

Modifiers:
  --dry-run           Preview all actions without modifying any files or installing packages
  --adopt-existing    Allow replacing existing non-template files (always backs up first: 700/600)
  -h, --help          Show this help message and exit

Safety guarantees:
  - Backups are stored in: $HOME/ws/env/capabilities/local/backups/bootstrap-<timestamp>/
    (directory mode 700, backed-up file mode 600).
  - Existing files without the managed header cause an explicit conflict abort unless
    --adopt-existing is passed.
  - Never prints plaintext API keys or tokens.
EOF
}

# --- Argument parsing ---
if [[ $# -eq 0 ]]; then
  usage
  exit 0
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)        DRY_RUN=1 ;;
    --adopt-existing) ADOPT_EXISTING=1 ;;
    --check)          DO_CHECK=1 ;;
    --shell)          DO_SHELL=1 ;;
    --workspace)      DO_WORKSPACE=1 ;;
    --tools)          DO_TOOLS=1 ;;
    --verify)         DO_VERIFY=1 ;;
    -h|--help)        usage; exit 0 ;;
    *)
      log_err "Unknown option: $1"
      usage
      exit 2
      ;;
  esac
  shift
done

if [[ $DO_CHECK -eq 0 && $DO_SHELL -eq 0 && $DO_WORKSPACE -eq 0 && $DO_TOOLS -eq 0 && $DO_VERIFY -eq 0 ]]; then
  log_warn "No action specified (use --shell, --workspace, --tools, --check, or --verify)."
  usage
  exit 0
fi

# --- Backup & safe deployment helpers ---
ensure_backup_dir() {
  if [[ $BACKUP_CREATED -eq 0 ]]; then
    mkdir -p "$BACKUP_ROOT"
    mkdir -p "$BACKUP_DIR"
    chmod 700 "$BACKUP_DIR"
    BACKUP_CREATED=1
  fi
}

backup_file() {
  local target="$1"
  local label="$2"
  ensure_backup_dir
  local dest="$BACKUP_DIR/$label"
  cp -p "$target" "$dest"
  chmod 600 "$dest"
  log_info "Backed up $target -> $dest (dir 700, file 600)"
}

is_managed_file() {
  local target="$1"
  [[ -f "$target" ]] && grep -Fq "$MANAGED_MARKER" "$target"
}

# Deploy rendered content from a temp file to target path with conflict & backup guard.
# Returns 0 on success/dry-run, exits non-zero on unmanaged conflict during real apply.
deploy_file() {
  local rendered_src="$1"
  local target="$2"
  local backup_label="$3"

  if [[ ! -e "$target" ]]; then
    if [[ $DRY_RUN -eq 1 ]]; then
      log_dry "CREATE $target (from template)"
      return 0
    fi
    mkdir -p "$(dirname "$target")"
    cp "$rendered_src" "$target"
    log_ok "Created $target"
    return 0
  fi

  if cmp -s "$rendered_src" "$target"; then
    log_ok "Unchanged (zero drift): $target"
    return 0
  fi

  if is_managed_file "$target"; then
    if [[ $DRY_RUN -eq 1 ]]; then
      log_dry "UPDATE managed file $target (would backup to $BACKUP_DIR/$backup_label [700/600])"
      return 0
    fi
    backup_file "$target" "$backup_label"
    cp "$rendered_src" "$target"
    log_ok "Updated managed file: $target"
    return 0
  fi

  # Non-template conflict
  if [[ $DRY_RUN -eq 1 ]]; then
    if [[ $ADOPT_EXISTING -eq 1 ]]; then
      log_dry "ADOPT non-template file $target (would backup to $BACKUP_DIR/$backup_label [700/600] then overwrite)"
    else
      log_warn "[CONFLICT] $target exists and is NOT managed by bootstrap."
      log_dry  "ABORT would trigger in apply mode. Inspect diff or re-run with --adopt-existing to backup(700/600) & replace."
    fi
    return 0
  fi

  if [[ $ADOPT_EXISTING -eq 1 ]]; then
    backup_file "$target" "$backup_label"
    cp "$rendered_src" "$target"
    log_ok "Adopted and replaced $target (original backed up)"
    return 0
  fi

  log_err "CONFLICT: $target exists and does not contain managed marker ($MANAGED_MARKER)."
  log_err "Refusing to overwrite personal configuration. Diff against template or pass --adopt-existing (auto-backups with 700/600)."
  exit 1
}

render_workspace_yaml() {
  local out_file="$1"
  # Safe literal replacement of __HOME__ with $HOME via python3 or awk (handles slashes safely)
  if command -v python3 >/dev/null 2>&1; then
    python3 -c '
import os, sys
src, dst = sys.argv[1], sys.argv[2]
home = os.environ["HOME"]
with open(src, "r", encoding="utf-8") as f:
    content = f.read().replace("__HOME__", home)
with open(dst, "w", encoding="utf-8") as f:
    f.write(content)
' "$WORKSPACE_TEMPLATE" "$out_file"
  else
    awk -v home="$HOME" '{ gsub(/__HOME__/, home); print }' "$WORKSPACE_TEMPLATE" > "$out_file"
  fi
}

# --- Step 1: Shell templates ---
run_shell() {
  log_info "=== Step: Shell templates (.zshenv, .zprofile, .zshrc) ==="
  if [[ ! -d "$ZSH_TEMPLATE_DIR" ]]; then
    log_warn "No zsh template directory found at $ZSH_TEMPLATE_DIR; skipping shell template deployment."
    return 0
  fi
  local name src target
  for name in .zshenv .zprofile .zshrc; do
    src="$ZSH_TEMPLATE_DIR/${name}.template"
    target="$HOME/$name"
    if [[ ! -f "$src" ]]; then
      log_warn "Missing template: $src (skipping)"
      continue
    fi
    deploy_file "$src" "$target" "home_${name#.}"
  done
}

# --- Step 2: Workspace template & directories ---
run_workspace() {
  log_info "=== Step: Workspace layout & workspace.yaml ==="
  local dirs=(
    "$HOME/ws/env"
    "$HOME/ws/env/projects"
    "$HOME/ws/env/logs"
    "$HOME/ws/env/sandbox"
    "$HOME/ws/env/knowledge"
    "$HOME/ws/localStore"
    "$HOME/ws/project"
    "$HOME/ws/scratch"
    "$HOME/.local/bin"
  )
  local d
  for d in "${dirs[@]}"; do
    if [[ ! -d "$d" ]]; then
      if [[ $DRY_RUN -eq 1 ]]; then
        log_dry "MKDIR $d"
      else
        mkdir -p "$d"
        log_ok "Created directory: $d"
      fi
    fi
  done

  if [[ ! -f "$WORKSPACE_TEMPLATE" ]]; then
    log_err "Missing template: $WORKSPACE_TEMPLATE"
    exit 1
  fi

  local tmp_yaml
  tmp_yaml="$(mktemp)"
  trap 'rm -f "${tmp_yaml:-}"' RETURN
  render_workspace_yaml "$tmp_yaml"
  deploy_file "$tmp_yaml" "$HOME/ws/env/workspace.yaml" "workspace.yaml"
  rm -f "$tmp_yaml"
}

# --- Step 3: Tools installation & guidance ---
run_cmd_or_dry() {
  if [[ $DRY_RUN -eq 1 ]]; then
    log_dry "RUN: $*"
  else
    log_info "RUN: $*"
    "$@"
  fi
}

link_nvm_node_to_local_bin() {
  local nvm_dir="${NVM_DIR:-$HOME/.nvm}"
  local node_bin_dir=""

  if [[ -d "$nvm_dir/versions/node" ]]; then
    # Pick highest installed v24.x directory
    local latest_v24
    latest_v24="$(ls -1 "$nvm_dir/versions/node" 2>/dev/null | grep '^v24\.' | sort -V | tail -n 1 || true)"
    if [[ -n "$latest_v24" && -x "$nvm_dir/versions/node/$latest_v24/bin/node" ]]; then
      node_bin_dir="$nvm_dir/versions/node/$latest_v24/bin"
    fi
  fi

  if [[ -z "$node_bin_dir" ]]; then
    log_warn "nvm Node v24 not found under $nvm_dir/versions/node."
    log_info "Single Node provider guidance:"
    log_info "  1) Install nvm: https://github.com/nvm-sh/nvm"
    log_info "  2) nvm install 24 && nvm alias default 24"
    log_info "  3) Re-run bootstrap.sh --tools to create ~/.local/bin/{node,npm,npx} symlinks"
    return 0
  fi

  local tool target_link src_bin
  for tool in node npm npx; do
    src_bin="$node_bin_dir/$tool"
    target_link="$HOME/.local/bin/$tool"
    if [[ -L "$target_link" && "$(readlink "$target_link")" == "$src_bin" ]]; then
      log_ok "Symlink unchanged: $target_link -> $src_bin"
    elif [[ $DRY_RUN -eq 1 ]]; then
      log_dry "LN -sfn $src_bin $target_link"
    else
      mkdir -p "$HOME/.local/bin"
      ln -sfn "$src_bin" "$target_link"
      log_ok "Linked $target_link -> $src_bin"
    fi
  done
}

run_tools() {
  log_info "=== Step: Tools (Brewfile, Node/nvm, Python/uv, npm global) ==="

  # 3.1 Homebrew bundle
  if command -v brew >/dev/null 2>&1; then
    run_cmd_or_dry brew bundle install --file="$BREWFILE"
  else
    log_warn "Homebrew not found. Install Homebrew first: https://brew.sh"
  fi

  # 3.2 Node single provider (nvm v24 -> ~/.local/bin/{node,npm,npx})
  log_info "--- Node single provider (nvm v24) ---"
  link_nvm_node_to_local_bin

  # 3.3 Python 3.11+ via uv
  log_info "--- Python 3.11+ via uv ---"
  if command -v uv >/dev/null 2>&1 || [[ $DRY_RUN -eq 1 ]]; then
    run_cmd_or_dry uv python install 3.11
  else
    log_warn "uv not found; install via Brewfile first."
  fi

  # 3.4 npm global tools
  log_info "--- npm global tools ---"
  if command -v npm >/dev/null 2>&1 || [[ $DRY_RUN -eq 1 ]]; then
    run_cmd_or_dry npm install -g @openai/codex
  else
    log_warn "npm not found; install Node v24 via nvm first."
  fi

  # 3.5 Standalone non-Brewfile clients
  cat <<'EOF'

--- Non-Brewfile Standalone Clients (install manually / on demand) ---
  1. Antigravity Desktop : brew install --cask antigravity  (or official installer)
  2. Claude Code         : brew install --cask claude-code  (or official installer)
  3. Codex CLI           : managed via `npm install -g @openai/codex` above (avoid duplicate cask `codex`)
  4. Orca                : brew tap stablyai/orca && brew install --cask stablyai/orca/orca
                           (WARNING: do NOT install official `homebrew/cask` `orca`, which is Plotly Orca)
EOF
}

# --- Step 4: Read-only check ---
check_three_shells() {
  local mode flag cmd_out
  log_info "--- Checking node & python3 across 3 zsh modes ---"
  for mode in "non-interactive:-c" "login:-lc" "interactive-login:-ilc"; do
    local label="${mode%%:*}"
    flag="${mode#*:}"
    cmd_out="$(zsh "$flag" 'printf "node=%s (%s) | python3=%s (%s)" "$(command -v node || echo MISSING)" "$(node -v 2>/dev/null || echo n/a)" "$(command -v python3 || echo MISSING)" "$(python3 --version 2>/dev/null || echo n/a)"' 2>/dev/null || echo "shell-check-failed")"
    printf '  [%-17s] %s\n' "$label" "$cmd_out"
  done
}

check_template_status() {
  log_info "--- Checking managed template alignment (read-only) ---"
  if [[ -d "$ZSH_TEMPLATE_DIR" ]]; then
    local name src target
    for name in .zshenv .zprofile .zshrc; do
      src="$ZSH_TEMPLATE_DIR/${name}.template"
      target="$HOME/$name"
      [[ -f "$src" ]] || continue
      if [[ ! -e "$target" ]]; then
        log_warn "Missing: $target"
      elif cmp -s "$src" "$target"; then
        log_ok "Aligned: $target"
      elif is_managed_file "$target"; then
        log_warn "Drifted managed file: $target"
      else
        log_info "Unmanaged personal file (protected from overwrite): $target"
      fi
    done
  fi

  local tmp_yaml
  tmp_yaml="$(mktemp)"
  render_workspace_yaml "$tmp_yaml"
  if [[ ! -e "$HOME/ws/env/workspace.yaml" ]]; then
    log_warn "Missing: $HOME/ws/env/workspace.yaml"
  elif cmp -s "$tmp_yaml" "$HOME/ws/env/workspace.yaml"; then
    log_ok "Aligned: $HOME/ws/env/workspace.yaml"
  elif is_managed_file "$HOME/ws/env/workspace.yaml"; then
    log_warn "Drifted managed file: $HOME/ws/env/workspace.yaml"
  else
    log_info "Unmanaged workspace.yaml (protected from overwrite): $HOME/ws/env/workspace.yaml"
  fi
  rm -f "$tmp_yaml"
}

run_check() {
  log_info "=== Step: Read-only environment check ==="

  # 1. Safe env vars only (never dump full env)
  log_info "--- Workspace environment variables ---"
  printf '  AI_WORKSPACE=%s\n' "${AI_WORKSPACE:-<unset>}"
  printf '  AI_CAPABILITY_HOME=%s\n' "${AI_CAPABILITY_HOME:-<unset>}"

  # 2. 3-shell node & python3
  check_three_shells

  # 3. Core CLI tools
  log_info "--- Core CLI tools ---"
  local missing_cli=()
  local bin
  for bin in brew uv rg fd sg delta lazygit tmux zellij yazi starship rtk pyenv goenv sops age; do
    if command -v "$bin" >/dev/null 2>&1; then
      printf '  [OK]   %-10s -> %s\n' "$bin" "$(command -v "$bin")"
    else
      printf '  [MISS] %-10s\n' "$bin"
      missing_cli+=("$bin")
    fi
  done
  if [[ ${#missing_cli[@]} -gt 0 ]]; then
    log_warn "Missing CLI tools: ${missing_cli[*]}"
  fi

  # 4. Brewfile check (read-only)
  if command -v brew >/dev/null 2>&1 && [[ -f "$BREWFILE" ]]; then
    log_info "--- Brewfile check ---"
    if HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --file="$BREWFILE" >/dev/null 2>&1; then
      log_ok "Brewfile satisfied"
    else
      log_warn "Brewfile has missing items (run: brew bundle check --verbose --file=\"$BREWFILE\")"
    fi
  fi

  # 5. aihub doctor (read-only)
  log_info "--- aihub doctor ---"
  if command -v aihub >/dev/null 2>&1; then
    aihub doctor 2>&1 || log_warn "aihub doctor reported issues"
  else
    log_warn "aihub not found on PATH"
  fi

  # 6. mcp-call servers (redacted)
  log_info "--- mcp-call servers (redacted) ---"
  if command -v mcp-call >/dev/null 2>&1; then
    mcp-call servers 2>&1 | sed -E 's/(sk-|ghp_|xoxb-|Bearer )[A-Za-z0-9._-]+/\1***REDACTED***/g' || log_warn "mcp-call servers returned non-zero"
  else
    log_warn "mcp-call not found on PATH"
  fi

  # 7. Template alignment
  check_template_status
}

# --- Step 5: Full verification including hard gates & second-run zero-drift ---
run_verify() {
  log_info "=== Step: Verification & second-run zero-drift test ==="
  run_check

  log_info "--- Hard gate 1: aihub doctor & manifest zero-drift ---"
  if ! command -v aihub >/dev/null 2>&1; then
    log_err "Hard gate FAILED: aihub not found on PATH"
    exit 1
  fi
  if ! aihub doctor >/dev/null 2>&1; then
    log_err "Hard gate FAILED: aihub doctor exited non-zero (run 'aihub doctor' for details)"
    exit 1
  fi
  log_ok "Hard gate passed: aihub doctor exited 0"

  if ! aihub manifest --check >/dev/null 2>&1; then
    log_err "Hard gate FAILED: MANIFEST.md drift detected (run 'aihub manifest')"
    exit 1
  fi
  log_ok "Hard gate passed: aihub manifest --check zero-drift"

  log_info "--- Hard gate 2: mcp-call servers sanitized smoke check ---"
  if ! command -v mcp-call >/dev/null 2>&1; then
    log_err "Hard gate FAILED: mcp-call not found on PATH"
    exit 1
  fi
  local mcp_out
  if ! mcp_out="$(mcp-call servers 2>&1)"; then
    log_err "Hard gate FAILED: mcp-call servers exited non-zero"
    exit 1
  fi
  if printf '%s\n' "$mcp_out" | grep -qE '(sk-[A-Za-z0-9]{16,}|ghp_[A-Za-z0-9]{20,}|xoxb-[A-Za-z0-9-]{20,})'; then
    log_err "Hard gate FAILED: potential unredacted secret detected in mcp-call output"
    exit 1
  fi
  log_ok "Hard gate passed: mcp-call servers smoke check OK (redacted)"

  log_info "--- Hard gate 3: Second-run zero-drift sandbox test (isolated temp HOME) ---"
  local sandbox_home
  sandbox_home="$(mktemp -d)"
  trap 'rm -rf "${sandbox_home:-}"' RETURN

  HOME="$sandbox_home" "$SCRIPT_DIR/bootstrap.sh" --workspace >/dev/null
  local second_out
  second_out="$(HOME="$sandbox_home" "$SCRIPT_DIR/bootstrap.sh" --workspace 2>&1)"
  local changed_count
  changed_count="$(printf '%s\n' "$second_out" | { grep -E 'Created |Updated |Adopted |Backed up ' || true; } | wc -l | tr -d ' ')"
  if [[ "$changed_count" -eq 0 ]]; then
    log_ok "Second-run zero-drift passed (0 changes, 0 backups on repeat run)"
  else
    log_err "Second-run zero-drift FAILED ($changed_count unexpected mutations):"
    printf '%s\n' "$second_out" >&2
    rm -rf "$sandbox_home"
    exit 1
  fi
  rm -rf "$sandbox_home"
}

# --- Main dispatch ---
if [[ $DO_SHELL -eq 1 ]]; then
  run_shell
fi
if [[ $DO_WORKSPACE -eq 1 ]]; then
  run_workspace
fi
if [[ $DO_TOOLS -eq 1 ]]; then
  run_tools
fi
if [[ $DO_CHECK -eq 1 ]]; then
  run_check
fi
if [[ $DO_VERIFY -eq 1 ]]; then
  run_verify
fi
