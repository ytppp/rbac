#!/usr/bin/env bash
# 备份可用性抽查：把备份恢复到临时库，核对表数量后删掉临时库
# 与 restore.sh 的区别：完全不碰线上库，可以安全地定时执行
#
# 用法：
#   ./deploy/backup/verify.sh                    # 默认抽查最新一份备份
#   ./deploy/backup/verify.sh /path/to/xxx.sql.gz
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$ROOT_DIR"

COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.prod.yml}"
ENV_FILE="${ENV_FILE:-.env.production}"
BACKUP_DIR="${BACKUP_DIR:-$ROOT_DIR/backups}"

env_value() {
  grep -E "^$1=" "$ENV_FILE" 2>/dev/null | tail -n 1 | cut -d= -f2- || true
}

DB_USER="$(env_value DB_USER)"
DB_NAME="$(env_value DB_NAME)"

FILE="${1:-}"
if [ -z "$FILE" ]; then
  FILE="$(ls -1t "$BACKUP_DIR/${DB_NAME}_"*.sql.gz 2>/dev/null | head -n 1 || true)"
fi

if [ -z "$FILE" ] || [ ! -f "$FILE" ]; then
  echo "[$(date '+%F %T')] 找不到可抽查的备份文件" >&2
  exit 1
fi

TEMP_DB="${DB_NAME}_verify_$(date +%s)"
compose() { docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" "$@"; }

cleanup() {
  compose exec -T db psql -U "$DB_USER" -d postgres -q \
    -c "DROP DATABASE IF EXISTS ${TEMP_DB}" >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "[$(date '+%F %T')] 抽查 $(basename "$FILE") → 临时库 $TEMP_DB"
compose exec -T db psql -U "$DB_USER" -d postgres -q -c "CREATE DATABASE ${TEMP_DB}"

gzip -dc "$FILE" | compose exec -T db psql -U "$DB_USER" -d "$TEMP_DB" -v ON_ERROR_STOP=1 -q >/dev/null

TABLE_COUNT="$(compose exec -T db psql -U "$DB_USER" -d "$TEMP_DB" -tAc \
  "select count(*) from information_schema.tables where table_schema = 'public'")"
TABLE_COUNT="${TABLE_COUNT//[[:space:]]/}"

if [ "$TABLE_COUNT" -lt 10 ]; then
  echo "[$(date '+%F %T')] 抽查失败：临时库只有 $TABLE_COUNT 张表，备份可能不完整" >&2
  exit 1
fi

echo "[$(date '+%F %T')] 抽查通过：${TABLE_COUNT} 张表，临时库已清理"
