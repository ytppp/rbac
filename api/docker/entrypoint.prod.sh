#!/usr/bin/env bash
# 生产容器启动脚本
# - api：等待数据库 → 迁移 → 写入初始权限/角色（种子幂等）→ 启动 Puma
# - sidekiq：设置 SKIP_DB_PREPARE=1，只等待数据库，避免与 api 并发迁移
set -e

DB_HOST="${DB_HOST:-db}"
DB_PORT="${DB_PORT:-5432}"
DB_USER="${DB_USER:-postgres}"

echo "==> 等待 PostgreSQL (${DB_HOST}:${DB_PORT}) 就绪..."
until pg_isready -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" >/dev/null 2>&1; do
  sleep 1
done
echo "==> PostgreSQL 已就绪"

mkdir -p tmp/pids log

if [ "${SKIP_DB_PREPARE:-0}" != "1" ]; then
  echo "==> 执行数据库迁移"
  bundle exec rails db:prepare

  if [ "${RUN_SEEDS:-1}" = "1" ]; then
    echo "==> 写入初始权限、角色与账号（幂等；生产账号密码由 ADMIN_PASSWORD / MANAGER_PASSWORD 提供）"
    bundle exec rails db:seed
  fi
fi

echo "==> 启动服务：$*"
exec "$@"
