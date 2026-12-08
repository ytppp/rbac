#!/usr/bin/env bash
# PostgreSQL 备份：pg_dump → gzip → 校验 → 本地保留 N 天 → 可选上传对象存储
#
# 用法：
#   ./deploy/backup/backup.sh
# 环境变量：
#   ENV_FILE/.env.production  数据库账号来源
#   BACKUP_DIR                本地备份目录（默认仓库下 backups/）
#   BACKUP_KEEP_DAYS          本地保留天数（默认 7）
#   S3_BUCKET                 填了且宿主装了 aws cli 就上传到 s3://$S3_BUCKET/db-backups/
#
# 定时任务示例见 deploy/backup/crontab.example
#
# 覆盖范围：只备份 PostgreSQL 全库。
#   public/uploads 不在本脚本里——用对象存储（UPLOAD_DRIVER=s3）时依赖桶的版本控制 / 生命周期策略；
#   仍用本地存储（UPLOAD_DRIVER=local）时，请另外把 uploads_data 卷打包备份。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$ROOT_DIR"

COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.prod.yml}"
ENV_FILE="${ENV_FILE:-.env.production}"
BACKUP_DIR="${BACKUP_DIR:-$ROOT_DIR/backups}"
BACKUP_KEEP_DAYS="${BACKUP_KEEP_DAYS:-7}"

# 只取需要的键，不 source 整个文件，避免执行到里面的任意内容
env_value() {
  grep -E "^$1=" "$ENV_FILE" 2>/dev/null | tail -n 1 | cut -d= -f2- || true
}

DB_USER="$(env_value DB_USER)"
DB_NAME="$(env_value DB_NAME)"
S3_BUCKET="$(env_value S3_BUCKET)"

if [ -z "$DB_USER" ] || [ -z "$DB_NAME" ]; then
  echo "[$(date '+%F %T')] 读取 $ENV_FILE 里的 DB_USER / DB_NAME 失败" >&2
  exit 1
fi

mkdir -p "$BACKUP_DIR"
STAMP="$(date +%Y%m%d_%H%M%S)"
FILE="$BACKUP_DIR/${DB_NAME}_${STAMP}.sql.gz"

echo "[$(date '+%F %T')] 开始备份 $DB_NAME → $FILE"

# 先写临时文件，校验通过再改名，避免半截文件被当成可用备份
TMP_FILE="${FILE}.part"
if ! docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" exec -T db \
      pg_dump -U "$DB_USER" -d "$DB_NAME" --no-owner --no-privileges --clean --if-exists \
      | gzip -9 > "$TMP_FILE"; then
  echo "[$(date '+%F %T')] pg_dump 失败" >&2
  rm -f "$TMP_FILE"
  exit 1
fi

# 校验：gzip 完整 + 内容里确实有建表语句
if ! gzip -t "$TMP_FILE"; then
  echo "[$(date '+%F %T')] 备份文件损坏（gzip 校验失败）" >&2
  rm -f "$TMP_FILE"
  exit 1
fi

if ! gzip -dc "$TMP_FILE" | head -n 300 | grep -q "CREATE TABLE"; then
  echo "[$(date '+%F %T')] 备份内容异常（没有建表语句）" >&2
  rm -f "$TMP_FILE"
  exit 1
fi

mv "$TMP_FILE" "$FILE"
echo "[$(date '+%F %T')] 备份完成：$(du -h "$FILE" | cut -f1)"

# 清理过期备份（只删匹配当前库名的文件）
find "$BACKUP_DIR" -name "${DB_NAME}_*.sql.gz" -type f -mtime +"$BACKUP_KEEP_DAYS" -print -delete

# 异地副本：桶建议开启版本控制，防止误删
if [ -n "$S3_BUCKET" ]; then
  if command -v aws >/dev/null 2>&1; then
    aws s3 cp "$FILE" "s3://${S3_BUCKET}/db-backups/$(basename "$FILE")" --storage-class STANDARD_IA
    echo "[$(date '+%F %T')] 已上传 s3://${S3_BUCKET}/db-backups/"
  else
    echo "[$(date '+%F %T')] 未安装 aws cli，跳过上传（本地备份已生成）" >&2
  fi
fi
