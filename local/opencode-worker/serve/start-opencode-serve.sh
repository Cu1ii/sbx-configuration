#!/usr/bin/env bash
set -euo pipefail

# 用法: start-opencode-serve.sh [password-file] [port]
PASSWORD_FILE="${1:-$HOME/.config/opencode/mcp-server.password}"
PORT="${2:-14096}"
HOST="127.0.0.1"

if [[ ! -f "$PASSWORD_FILE" ]]; then
  echo "start-opencode-serve: password file not found: $PASSWORD_FILE" >&2
  echo "Create it with: openssl rand -base64 24 > \"$PASSWORD_FILE\" && chmod 600 \"$PASSWORD_FILE\"" >&2
  exit 1
fi

FILE_MODE="$(stat -f '%Lp' "$PASSWORD_FILE" 2>/dev/null || stat -c '%a' "$PASSWORD_FILE" 2>/dev/null || echo "")"
if [[ -n "$FILE_MODE" && "$FILE_MODE" != "600" && "$FILE_MODE" != "400" ]]; then
  echo "start-opencode-serve: WARNING: $PASSWORD_FILE permissions are $FILE_MODE (recommended: 600)" >&2
fi

PASSWORD="$(tr -d '\r\n' < "$PASSWORD_FILE")"
if [[ -z "$PASSWORD" ]]; then
  echo "start-opencode-serve: password file is empty: $PASSWORD_FILE" >&2
  exit 1
fi

# 优先用 which 解析；launchd 默认 PATH 极简，仅做定位兜底而不修改 PATH
if BIN="$(which opencode 2>/dev/null)"; then
  :
elif [[ -x /opt/homebrew/bin/opencode ]]; then
  BIN="/opt/homebrew/bin/opencode"
elif [[ -x /usr/local/bin/opencode ]]; then
  BIN="/usr/local/bin/opencode"
else
  echo "start-opencode-serve: 'opencode' binary not found" >&2
  exit 1
fi

OPENCODE_PASSWORD="$PASSWORD" exec "$BIN" serve --hostname "$HOST" --port "$PORT"
