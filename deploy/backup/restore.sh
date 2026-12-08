#!/usr/bin/env bash
# 从备份恢复 PostgreSQL
#
# 用法：
#   CONFIRM=yes ./deploy/backup/restore.sh /path/to/tracemark_production_20261208_031500.sql.gz
#
# 行为：
#   1. 先对当前库做一次备份（回滚用）
#   2. 停掉 api / sidekiq，避免恢复过程中继续写入
#   3. 用备份里的 DROP + CREATE 覆盖现有表结构
#   4. 重新启动服务并做健康检查
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$ROOT_DIR"

COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.prod.yml}"
ENV_FILE="${ENV_FILE:-.env.production}"

env_value() {
  grep -E "^$1=" "$ENV_FILE" 2>/dev/null | tail -n 1 | cut -d= -f2- || true
}

DB_USER="$(env_value DB_USER)"
DB_NAME="$(env_value DB_NAME)"

FILE="${1:-}"
if [ -z "$FILE" ] || [ ! -f "$FILE" ]; then
  echo "用法：CONFIRM=yes $0 <dump.sql.gz>" >&2
  exit 1
fi

if [ "${CONFIRM:-}" != "yes" ]; then
  echo "恢复会覆盖 $DB_NAME 的现有数据。确认无误后加 CONFIRM=yes 重新执行。" >&2
  exit 1
fi

# 恢复前兜底：先备份当前状态，出问题还能回去
echo "[$(date '+%F %T')] 恢复前先备份当前库"
"$SCRIPT_DIR/backup.sh"

echo "[$(date '+%F %T')] 停止写入服务"
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" stop api sidekiq

echo "[$(date '+%F %T')] 开始恢复 $FILE"
if ! gzip -dc "$FILE" | docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" exec -T db \
      psql -U "$DB_USER" -d "$DB_NAME" -v ON_ERROR_STOP=1 -q >/dev/null; then
  echo "[$(date '+%F %T')] 恢复失败，api / sidekiq 保持停止状态，请用恢复前的备份回滚" >&2
  exit 1
fi

# 简单核对：public schema 下的表数量
TABLE_COUNT="$(docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" exec -T db \
  psql -U "$DB_USER" -d "$DB_NAME" -tAc \
  "select count(*) from information_schema.tables where table_schema = 'public'")"
echo "[$(date '+%F %T')] 恢复完成，public schema 表数量：${TABLE_COUNT//[[:space:]]/}"

echo "[$(date '+%F %T')] 启动服务"
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" start api sidekiq

echo "[$(date '+%F %T')] 等待健康检查"
sleep 10
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" ps api
