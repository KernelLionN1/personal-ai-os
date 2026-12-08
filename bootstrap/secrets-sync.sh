#!/usr/bin/env bash
set -euo pipefail

# sops + age 本地/跨机密钥同步脚本（零明文回显、强制 600 权限）
# 目标文件（均不入普通 Git）：
#   - ~/ws/env/capabilities/mcp/local-servers.json
#   - ~/ws/env/capabilities/local/mcp-overrides.json
# 密文目录（仅可入私有 Git 或加密同步）：
#   - ~/ws/env/bootstrap/secrets/*.enc.json

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CAP_HOME="${AI_CAPABILITY_HOME:-$HOME/ws/env/capabilities}"
KEY_DIR="$HOME/.config/sops/age"
KEY_FILE="$KEY_DIR/keys.txt"
SOPS_CFG="$SCRIPT_DIR/.sops.yaml"
ENC_DIR="$SCRIPT_DIR/secrets"

PAIRS=(
  "mcp-local-servers.enc.json:$CAP_HOME/mcp/local-servers.json"
  "mcp-overrides.enc.json:$CAP_HOME/local/mcp-overrides.json"
)

usage() {
  cat <<'EOF'
Usage: secrets-sync.sh [--init-key | --encrypt | --decrypt | --check | --help]

  --init-key  生成本机 ~/.config/sops/age/keys.txt (600) 并渲染 bootstrap/.sops.yaml
  --encrypt   将本机明文 JSON 加密写入 bootstrap/secrets/*.enc.json（跳过不存在的源）
  --decrypt   将 bootstrap/secrets/*.enc.json 解密落盘为 600 权限本地文件（零明文回显）
  --check     只读检查 sops/age、私钥权限与密文文件就绪度
EOF
}

need_bin() {
  local bin="$1"
  if ! command -v "$bin" >/dev/null 2>&1; then
    echo "[ERR] 缺少依赖: $bin（先执行: brew install sops age）" >&2
    exit 1
  fi
}

cmd_init_key() {
  need_bin age-keygen
  mkdir -p "$KEY_DIR" "$ENC_DIR"
  chmod 700 "$KEY_DIR"
  if [[ -f "$KEY_FILE" ]]; then
    chmod 600 "$KEY_FILE"
    echo "[OK]  复用已有 age 私钥: $KEY_FILE (600)"
  else
    age-keygen -o "$KEY_FILE" >/dev/null 2>&1
    chmod 600 "$KEY_FILE"
    echo "[OK]  已生成新 age 私钥: $KEY_FILE (600)"
    echo "[TIP] 请立即将 $KEY_FILE 中以 AGE-SECRET-KEY- 开头的一行备份到系统密码管理器（严禁入 Git）"
  fi

  local pub
  pub="$(grep -E '^# public key: ' "$KEY_FILE" | head -n 1 | awk '{print $4}')"
  if [[ -z "$pub" ]]; then
    echo "[ERR] 无法从 $KEY_FILE 提取公钥" >&2
    exit 1
  fi
  sed "s|__AGE_PUBLIC_KEY__|$pub|g" "$SCRIPT_DIR/.sops.yaml.template" > "$SOPS_CFG"
  echo "[OK]  已更新 $SOPS_CFG (public key: $pub)"
}

cmd_encrypt() {
  need_bin sops
  [[ -f "$SOPS_CFG" ]] || { echo "[ERR] 缺少 $SOPS_CFG，请先执行 --init-key" >&2; exit 1; }
  mkdir -p "$ENC_DIR"
  local count=0 pair enc_name plain_path enc_path
  for pair in "${PAIRS[@]}"; do
    enc_name="${pair%%:*}"
    plain_path="${pair#*:}"
    enc_path="$ENC_DIR/$enc_name"
    if [[ ! -f "$plain_path" ]]; then
      echo "[SKIP] 未发现明文源: $plain_path"
      continue
    fi
    SOPS_AGE_KEY_FILE="$KEY_FILE" sops --config "$SOPS_CFG" -e "$plain_path" > "${enc_path}.tmp"
    mv "${enc_path}.tmp" "$enc_path"
    chmod 644 "$enc_path"
    echo "[OK]  已加密 -> $enc_path"
    count=$((count + 1))
  done
  echo "[DONE] 共加密 $count 个密钥文件（仅密文可入私有 Git）"
}

cmd_decrypt() {
  need_bin sops
  [[ -f "$KEY_FILE" ]] || { echo "[ERR] 缺少 age 私钥: $KEY_FILE（请从系统密码管理器恢复并 chmod 600）" >&2; exit 1; }
  chmod 600 "$KEY_FILE"
  local count=0 pair enc_name plain_path enc_path tmp_out
  for pair in "${PAIRS[@]}"; do
    enc_name="${pair%%:*}"
    plain_path="${pair#*:}"
    enc_path="$ENC_DIR/$enc_name"
    if [[ ! -f "$enc_path" ]]; then
      echo "[SKIP] 未发现密文文件: $enc_path"
      continue
    fi
    mkdir -p "$(dirname "$plain_path")"
    [[ "$(basename "$(dirname "$plain_path")")" == "local" ]] && chmod 700 "$(dirname "$plain_path")"
    tmp_out="${plain_path}.tmp.$$"
    (umask 077 && SOPS_AGE_KEY_FILE="$KEY_FILE" sops -d "$enc_path" > "$tmp_out")
    mv "$tmp_out" "$plain_path"
    chmod 600 "$plain_path"
    echo "[OK]  已解密落盘 (600) -> $plain_path"
    count=$((count + 1))
  done
  echo "[DONE] 共还原 $count 个本地密钥文件（全程零明文回显）"
}

cmd_check() {
  local ok=0
  for b in sops age age-keygen; do
    if command -v "$b" >/dev/null 2>&1; then
      echo "[OK]   $b -> $(command -v "$b")"
    else
      echo "[MISS] $b（可运行: brew install sops age）"
      ok=1
    fi
  done
  if [[ -f "$KEY_FILE" ]]; then
    echo "[OK]   age 私钥存在: $KEY_FILE"
  else
    echo "[MISS] age 私钥不存在: $KEY_FILE"
  fi
  if [[ -f "$SOPS_CFG" ]]; then
    echo "[OK]   .sops.yaml 已就绪"
  else
    echo "[MISS] .sops.yaml 未初始化（运行 --init-key）"
  fi
  for pair in "${PAIRS[@]}"; do
    local enc_path="$ENC_DIR/${pair%%:*}"
    local plain_path="${pair#*:}"
    echo "[INFO] ${pair%%:*}: enc=$( [[ -f "$enc_path" ]] && echo yes || echo no ), plain=$( [[ -f "$plain_path" ]] && echo yes || echo no )"
  done
  return $ok
}

case "${1:---help}" in
  --init-key) cmd_init_key ;;
  --encrypt)  cmd_encrypt ;;
  --decrypt)  cmd_decrypt ;;
  --check)    cmd_check ;;
  --help|-h)  usage ;;
  *) echo "[ERR] 未知参数: $1" >&2; usage; exit 1 ;;
esac
