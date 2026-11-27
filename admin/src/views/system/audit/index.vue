<template>
  <div class="page-container">
    <div class="page-card">
      <div class="table-toolbar">
        <el-input
          v-model="query.keyword"
          placeholder="搜索对象 / 操作人"
          clearable
          style="width: 200px"
          @keyup.enter="handleSearch"
        />
        <el-select v-model="query.action_type" placeholder="操作类型" clearable style="width: 140px">
          <el-option v-for="item in actionOptions" :key="item.value" :label="item.text" :value="item.value" />
        </el-select>
        <el-select v-model="query.target_type" placeholder="对象类型" clearable style="width: 130px">
          <el-option v-for="item in targetOptions" :key="item.value" :label="item.text" :value="item.value" />
        </el-select>
        <el-date-picker
          v-model="query.dateRange"
          type="daterange"
          value-format="YYYY-MM-DD"
          start-placeholder="开始日期"
          end-placeholder="结束日期"
          range-separator="至"
          style="width: 240px"
        />
        <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
        <el-button :icon="Refresh" @click="handleReset">重置</el-button>
      </div>

      <el-table v-loading="loading" :data="list" border stripe>
        <el-table-column label="时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="操作人" width="190">
          <template #default="{ row }">
            <template v-if="row.operator">
              <p class="m-0 font-600">{{ row.operator.name }}</p>
              <span class="muted">{{ row.operator.email }}</span>
            </template>
            <span v-else class="muted">已删除用户</span>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="110">
          <template #default="{ row }">
            <el-tag size="small" :type="actionTagType(row.action)">{{ row.action_text }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="对象" min-width="180">
          <template #default="{ row }">
            <span class="muted">{{ row.target_type_text }}</span>
            <p class="m-0">{{ row.target_label || (row.target_id ? `#${row.target_id}` : '-') }}</p>
          </template>
        </el-table-column>
        <el-table-column label="变更摘要" min-width="300" show-overflow-tooltip>
          <template #default="{ row }">{{ changeSummary(row) }}</template>
        </el-table-column>
        <el-table-column prop="ip" label="IP" width="140" />
        <el-table-column label="操作" width="90" fixed="right">
          <template #default="{ row }">
            <el-button link type="primary" @click="openDetail(row)">详情</el-button>
          </template>
        </el-table-column>
      </el-table>

      <div class="pagination-wrapper">
        <el-pagination
          v-model:current-page="query.page"
          v-model:page-size="query.per_page"
          :total="total"
          :page-sizes="[10, 20, 50]"
          layout="total, sizes, prev, pager, next"
          @current-change="loadList"
          @size-change="handleSearch"
        />
      </div>
    </div>

    <el-dialog v-model="detailVisible" title="变更详情" width="680px">
      <template v-if="current">
        <el-descriptions :column="2" border>
          <el-descriptions-item label="时间">{{ formatTime(current.created_at) }}</el-descriptions-item>
          <el-descriptions-item label="IP">{{ current.ip || '-' }}</el-descriptions-item>
          <el-descriptions-item label="操作人">
            {{ current.operator ? `${current.operator.name}（${current.operator.email}）` : '已删除用户' }}
          </el-descriptions-item>
          <el-descriptions-item label="操作">{{ current.action_text }}</el-descriptions-item>
          <el-descriptions-item label="对象类型">{{ current.target_type_text }}</el-descriptions-item>
          <el-descriptions-item label="对象">
            {{ current.target_label || (current.target_id ? `#${current.target_id}` : '-') }}
          </el-descriptions-item>
        </el-descriptions>

        <div v-if="currentRows.length" class="diff-list">
          <div class="diff-head">
            <span class="diff-key">字段</span>
            <span class="diff-before">变更前</span>
            <span class="diff-after">变更后</span>
          </div>
          <div v-for="item in currentRows" :key="item.key" class="diff-row">
            <span class="diff-key">{{ fieldText(item.key) }}</span>
            <span class="diff-before">{{ item.before }}</span>
            <span class="diff-after">{{ item.after }}</span>
          </div>
        </div>
        <el-empty v-else description="无字段变更记录" :image-size="70" />
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { Refresh, Search } from '@element-plus/icons-vue'
import { fetchAuditLogs, type AuditFilterOption, type AuditLogEntry } from '@/api/audit'
import { formatTime } from '@/utils/format'

interface ChangeRow {
  key: string
  before: string
  after: string
}

const FIELD_TEXT: Record<string, string> = {
  email: '邮箱',
  name: '名称',
  status: '状态',
  role_ids: '角色',
  code: '编码',
  description: '描述',
  permission_ids: '权限',
  type: '类型',
  parent_id: '上级',
  path: '路由',
  component: '组件',
  icon: '图标',
  sort: '排序',
  title: '标题',
  channel: '频道',
  disposition: '处置方式'
}

const STATUS_TEXT: Record<string, string> = {
  enabled: '启用',
  disabled: '禁用',
  draft: '草稿',
  pending: '待审',
  published: '已发布',
  archived: '已下架',
  rejected: '已驳回'
}

const loading = ref(false)
const list = ref<AuditLogEntry[]>([])
const total = ref(0)
const actionOptions = ref<AuditFilterOption[]>([])
const targetOptions = ref<AuditFilterOption[]>([])

const query = reactive({
  page: 1,
  per_page: 10,
  keyword: '',
  action_type: undefined as string | undefined,
  target_type: undefined as string | undefined,
  dateRange: null as [string, string] | null
})

const detailVisible = ref(false)
const current = ref<AuditLogEntry | null>(null)

const currentRows = computed(() => (current.value ? changeRowsOf(current.value) : []))

function fieldText(key: string) {
  return FIELD_TEXT[key] ?? key
}

function formatValue(value: unknown): string {
  if (value === undefined || value === null || value === '') return '—'
  if (Array.isArray(value)) return value.length ? value.join('、') : '空'
  if (typeof value === 'object') return JSON.stringify(value)
  return String(value)
}

function displayValue(key: string, value: unknown): string {
  const text = formatValue(value)
  if (key === 'status' && STATUS_TEXT[text]) return STATUS_TEXT[text]
  return text
}

/** 对比 before / after，只保留真正发生变化的字段 */
function changeRowsOf(log: AuditLogEntry): ChangeRow[] {
  const before = log.changeset?.before ?? {}
  const after = log.changeset?.after ?? {}
  const keys = Array.from(new Set([...Object.keys(before), ...Object.keys(after)]))

  return keys
    .map((key) => ({
      key,
      before: displayValue(key, before[key]),
      after: displayValue(key, after[key])
    }))
    .filter((row) => row.before !== row.after)
}

function changeSummary(log: AuditLogEntry): string {
  const rows = changeRowsOf(log)
  if (rows.length === 0) return '—'

  const text = rows.slice(0, 2).map((row) => `${fieldText(row.key)}：${row.before} → ${row.after}`).join('；')
  return rows.length > 2 ? `${text} 等 ${rows.length} 项` : text
}

function actionTagType(action: string) {
  if (['create', 'approve', 'restore', 'force_publish'].includes(action)) return 'success'
  if (['delete', 'reject', 'archive'].includes(action)) return 'danger'
  if (['status', 'reset_password', 'handle_report'].includes(action)) return 'warning'
  return 'info'
}

async function loadList() {
  loading.value = true
  try {
    const [start, end] = query.dateRange ?? []
    const result = await fetchAuditLogs({
      page: query.page,
      per_page: query.per_page,
      keyword: query.keyword || undefined,
      action_type: query.action_type,
      target_type: query.target_type,
      start_at: start ? `${start}T00:00:00` : undefined,
      end_at: end ? `${end}T23:59:59` : undefined
    })
    list.value = result.items
    total.value = result.meta.total
    actionOptions.value = result.filters.actions
    targetOptions.value = result.filters.target_types
  } finally {
    loading.value = false
  }
}

function handleSearch() {
  query.page = 1
  loadList()
}

function handleReset() {
  query.keyword = ''
  query.action_type = undefined
  query.target_type = undefined
  query.dateRange = null
  handleSearch()
}

function openDetail(row: AuditLogEntry) {
  current.value = row
  detailVisible.value = true
}

onMounted(loadList)
</script>

<style scoped>
.diff-list {
  margin-top: 16px;
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 10px;
  overflow: hidden;
}

.diff-head,
.diff-row {
  display: grid;
  grid-template-columns: 120px 1fr 1fr;
  gap: 12px;
  padding: 10px 14px;
  font-size: 13px;
}

.diff-head {
  background: var(--el-fill-color-light);
  color: var(--el-text-color-secondary);
  font-weight: 600;
}

.diff-row + .diff-row {
  border-top: 1px solid var(--el-border-color-lighter);
}

.diff-key {
  color: var(--el-text-color-secondary);
}

.diff-before {
  color: var(--el-color-danger);
  word-break: break-all;
}

.diff-after {
  color: var(--el-color-success);
  word-break: break-all;
}
</style>
