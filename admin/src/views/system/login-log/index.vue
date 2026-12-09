<template>
  <div class="page-container">
    <div class="page-card">
      <div class="summary-bar">
        <div class="summary-chip">
          <span>登录记录</span>
          <b>{{ summary.total }}</b>
        </div>
        <div class="summary-chip summary-chip--danger">
          <span>失败</span>
          <b>{{ summary.failed }}</b>
        </div>
        <div class="summary-chip summary-chip--warning">
          <span>异常</span>
          <b>{{ summary.abnormal }}</b>
        </div>
        <div class="summary-chip summary-chip--danger">
          <span>未处理异常</span>
          <b>{{ summary.unhandled_abnormal }}</b>
        </div>
      </div>

      <div class="table-toolbar">
        <el-input
          v-model="query.keyword"
          placeholder="搜索邮箱 / IP"
          clearable
          style="width: 220px"
          @keyup.enter="handleSearch"
        />
        <el-select v-model="query.success" placeholder="登录结果" clearable style="width: 130px">
          <el-option label="成功" :value="true" />
          <el-option label="失败" :value="false" />
        </el-select>
        <el-checkbox v-model="query.abnormal" @change="handleSearch">仅看异常</el-checkbox>
        <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
        <el-button :icon="Refresh" @click="handleReset">重置</el-button>
        <div class="spacer" />
        <el-button
          v-if="summary.unhandled_abnormal > 0"
          type="warning"
          plain
          :icon="CircleCheck"
          :loading="handlingAll"
          @click="handleAll"
        >
          全部标记已处理
        </el-button>
      </div>

      <el-table v-loading="loading" :data="list" border stripe>
        <el-table-column label="时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="用户" width="140">
          <template #default="{ row }">
            <span v-if="row.user_name">{{ row.user_name }}</span>
            <span v-else class="muted">未知账号</span>
          </template>
        </el-table-column>
        <el-table-column prop="email" label="邮箱" min-width="200" show-overflow-tooltip />
        <el-table-column prop="ip" label="IP" width="140" />
        <el-table-column label="结果" width="90">
          <template #default="{ row }">
            <el-tag :type="row.success ? 'success' : 'danger'" size="small">
              {{ row.success ? '成功' : '失败' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="失败原因" width="160" show-overflow-tooltip>
          <template #default="{ row }">
            <span v-if="row.failure_reason">{{ row.failure_reason }}</span>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
        <el-table-column label="异常原因" min-width="220" show-overflow-tooltip>
          <template #default="{ row }">
            <span v-if="row.abnormal" class="abnormal-text">{{ row.abnormal_reason }}</span>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
        <el-table-column label="设备" min-width="170" show-overflow-tooltip>
          <template #default="{ row }">
            <span class="muted">{{ row.user_agent || '—' }}</span>
            <span v-if="row.sid" class="sid-text">会话 {{ row.sid.slice(0, 8) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="处理状态" width="110">
          <template #default="{ row }">
            <el-tag v-if="!row.abnormal" size="small" type="info" effect="plain">—</el-tag>
            <el-tag v-else-if="row.handled" size="small" type="success" effect="plain">已处理</el-tag>
            <el-tag v-else size="small" type="danger" effect="plain">待处理</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="170" fixed="right">
          <template #default="{ row }">
            <div class="row-actions">
              <el-button
                v-if="row.session_active"
                link
                type="danger"
                @click="revokeDevice(row)"
              >
                下线设备
              </el-button>
              <el-button
                v-if="row.abnormal && !row.handled"
                link
                type="primary"
                @click="markHandled(row)"
              >
                标记已处理
              </el-button>
              <span v-if="!row.session_active && !(row.abnormal && !row.handled)" class="muted">—</span>
            </div>
          </template>
        </el-table-column>
      </el-table>

      <div class="pagination-wrapper">
        <el-pagination
          v-model:current-page="query.page"
          v-model:page-size="query.per_page"
          :total="total"
          :page-sizes="[20, 50, 100]"
          layout="total, sizes, prev, pager, next"
          @current-change="loadList"
          @size-change="handleSearch"
        />
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { CircleCheck, Refresh, Search } from '@element-plus/icons-vue'
import {
  fetchLoginLogs,
  handleAllLoginLogs,
  handleLoginLog,
  revokeLoginSession,
  type LoginLogItem
} from '@/api/loginLog'
import { useTodoStore } from '@/stores/todo'
import { formatTime } from '@/utils/format'

const todoStore = useTodoStore()
const loading = ref(false)
const handlingAll = ref(false)
const list = ref<LoginLogItem[]>([])
const total = ref(0)
const summary = reactive({ total: 0, failed: 0, abnormal: 0, unhandled_abnormal: 0 })

const query = reactive({
  page: 1,
  per_page: 20,
  keyword: '',
  success: undefined as boolean | undefined,
  abnormal: false
})

async function loadList() {
  loading.value = true
  try {
    const result = await fetchLoginLogs({
      page: query.page,
      per_page: query.per_page,
      keyword: query.keyword || undefined,
      success: query.success,
      abnormal: query.abnormal || undefined
    })
    list.value = result.items
    total.value = result.meta.total
    Object.assign(summary, result.summary)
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
  query.success = undefined
  query.abnormal = false
  handleSearch()
}

/** 单条标记已处理：更新行数据 + 汇总 + 顶栏/侧栏角标 */
async function markHandled(row: LoginLogItem) {
  try {
    const result = await handleLoginLog(row.id)
    Object.assign(row, result)
    ElMessage.success('已标记为已处理')
    await loadList()
    todoStore.refresh()
  } catch {
    // 错误提示已统一处理
  }
}

/** 一键清掉所有未处理异常登录 */
async function handleAll() {
  const confirmed = await ElMessageBox.confirm(
    `确认把 ${summary.unhandled_abnormal} 条未处理异常登录全部标记为已处理？`,
    '全部标记已处理',
    { type: 'warning', confirmButtonText: '标记已处理', cancelButtonText: '取消' }
  ).catch(() => false)
  if (!confirmed) return

  handlingAll.value = true
  try {
    await handleAllLoginLogs()
    ElMessage.success('已全部标记为已处理')
    await loadList()
    todoStore.refresh()
  } catch {
    // 错误提示已统一处理
  } finally {
    handlingAll.value = false
  }
}

/** 下线该次登录对应的设备：该设备会立即退出登录 */
async function revokeDevice(row: LoginLogItem) {
  const confirmed = await ElMessageBox.confirm(
    `确认下线 ${row.email || '该用户'} 在 ${row.ip || '未知 IP'} 的登录设备？该设备会立即退出登录。`,
    '下线设备',
    { type: 'warning', confirmButtonText: '下线', cancelButtonText: '取消' }
  ).catch(() => false)
  if (!confirmed) return

  try {
    const result = await revokeLoginSession(row.id)
    Object.assign(row, result)
    ElMessage.success('已下线该设备')
  } catch {
    // 错误提示已统一处理
  }
}

onMounted(loadList)
</script>

<style scoped>
.summary-bar {
  display: flex;
  gap: 12px;
  margin-bottom: 16px;
}

.summary-chip {
  display: flex;
  align-items: baseline;
  gap: 8px;
  padding: 10px 16px;
  border-radius: 12px;
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
  font-size: 13px;
}

.summary-chip b {
  font-size: 20px;
}

.summary-chip--danger {
  background: var(--el-color-danger-light-9);
  color: var(--el-color-danger);
}

.summary-chip--warning {
  background: var(--el-color-warning-light-9);
  color: var(--el-color-warning);
}

.muted {
  color: var(--el-text-color-secondary);
  font-size: 12px;
}

.abnormal-text {
  color: var(--el-color-danger);
  font-size: 12px;
}

/* 会话短标识：帮助运维把日志和设备列表对上 */
.sid-text {
  display: block;
  color: var(--el-text-color-placeholder);
  font-size: 11px;
  line-height: 1.4;
}

.row-actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}
</style>
