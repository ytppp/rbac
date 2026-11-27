<template>
  <div class="page-container">
    <div class="page-card">
      <div class="review-summary">
        <div class="summary-chip">
          <span class="summary-label">待审核</span>
          <b class="summary-value">{{ summary.pending }}</b>
        </div>
        <div class="summary-chip summary-chip--danger">
          <span class="summary-label">超时（&gt; {{ slaHours }}h）</span>
          <b class="summary-value">{{ summary.overdue }}</b>
        </div>
      </div>

      <el-tabs v-model="activeScope" class="review-tabs" @tab-change="handleScopeChange">
        <el-tab-pane label="待审核" name="pending">
          <template #label>
            <span>待审核</span>
            <el-badge v-if="pendingCount > 0" :value="pendingCount" class="tab-badge" />
          </template>
        </el-tab-pane>
        <el-tab-pane label="全部历史" name="all" />
        <el-tab-pane label="我处理的" name="my" />
      </el-tabs>

      <div class="table-toolbar">
        <el-input
          v-model="query.keyword"
          placeholder="搜索标题 / 作者 / 频道"
          clearable
          style="width: 220px"
          @keyup.enter="handleSearch"
        />
        <el-select v-model="query.channel" placeholder="全部频道" clearable style="width: 150px">
          <el-option v-for="item in channels" :key="item" :label="item" :value="item" />
        </el-select>
        <el-select v-model="query.status" placeholder="全部状态" clearable style="width: 130px">
          <el-option v-for="item in statusOptions" :key="item.value" :label="item.label" :value="item.value" />
        </el-select>
        <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
        <el-button :icon="Refresh" @click="handleReset">重置</el-button>
        <el-checkbox
          v-if="activeScope === 'pending'"
          v-model="query.overdue"
          class="overdue-check"
          @change="handleSearch"
        >
          仅看超时
        </el-checkbox>

        <div class="spacer" />

        <template v-if="activeScope === 'pending'">
          <el-button
            v-perm="'content:review:approve'"
            type="success"
            plain
            :disabled="selectedIds.length === 0"
            @click="handleBatchApprove"
          >
            批量通过
          </el-button>
          <el-button
            v-perm="'content:review:reject'"
            type="danger"
            plain
            :disabled="selectedIds.length === 0"
            @click="handleBatchReject"
          >
            批量驳回
          </el-button>
        </template>
        <el-button :icon="DataLine" @click="openStats">审核统计</el-button>
      </div>

      <el-table
        ref="tableRef"
        v-loading="loading"
        :data="list"
        row-key="id"
        border
        stripe
        :row-class-name="rowClassName"
        @selection-change="handleSelectionChange"
      >
        <el-table-column type="selection" width="48" :selectable="isSelectable" :reserve-selection="true" />
        <el-table-column label="封面" width="80">
          <template #default="{ row }">
            <el-image
              class="cover-thumb"
              :src="row.cover_url"
              fit="cover"
              :preview-src-list="[row.cover_url]"
              preview-teleported
            />
          </template>
        </el-table-column>
        <el-table-column prop="title" label="标题" min-width="220" show-overflow-tooltip />
        <el-table-column prop="author_name" label="作者" width="120" />
        <el-table-column prop="channel" label="频道" width="100" />
        <el-table-column label="状态" width="130">
          <template #default="{ row }">
            <el-tag size="small" :type="statusType(row.status)">{{ statusLabel(row.status) }}</el-tag>
            <div v-if="row.status === 'scheduled' && row.scheduled_at" class="muted">
              {{ formatTime(row.scheduled_at) }}
            </div>
          </template>
        </el-table-column>
        <el-table-column label="等待时长" width="130">
          <template #default="{ row }">
            <el-tag v-if="row.overdue" type="danger" size="small">
              超时 {{ row.waiting_hours }}h
            </el-tag>
            <span v-else-if="row.waiting_hours !== null && row.waiting_hours !== undefined" class="muted">
              {{ row.waiting_hours }} 小时
            </span>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
        <el-table-column v-if="isWide" label="上次动作" width="240">
          <template #default="{ row }">
            <div v-if="row.last_action" class="last-action">
              <el-tag :type="actionTagType(row.last_action)" size="small">{{ actionLabel(row.last_action) }}</el-tag>
              <span v-if="row.pending_since" class="pending-since">· {{ formatTime(row.pending_since) }}</span>
            </div>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
        <el-table-column label="原因 / 备注" min-width="200">
          <template #default="{ row }">
            <span v-if="row.last_reason" class="reason-text" :title="row.last_reason">
              {{ row.last_reason }}
            </span>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
        <el-table-column label="创建时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="200" fixed="right">
          <template #default="{ row }">
            <el-button link type="primary" @click="openDetail(row)">查看</el-button>
            <el-button
              v-if="row.status === 'pending'"
              v-perm="'content:review:approve'"
              link
              type="success"
              @click="handleApprove(row)"
            >
              通过
            </el-button>
            <el-button
              v-if="row.status === 'pending'"
              v-perm="'content:review:reject'"
              link
              type="danger"
              @click="openReject(row)"
            >
              驳回
            </el-button>
            <el-dropdown
              v-perm="'content:review:history'"
              trigger="click"
              @command="handleRowCommand(row, String($event))"
            >
              <el-button link type="primary" class="more-trigger">
                更多<el-icon class="more-arrow"><ArrowDown /></el-icon>
              </el-button>
              <template #dropdown>
                <el-dropdown-menu>
                  <el-dropdown-item command="history">审核历史</el-dropdown-item>
                </el-dropdown-menu>
              </template>
            </el-dropdown>
          </template>
        </el-table-column>

        <template #empty>
          <PageEmpty
            :title="emptyTitle"
            :description="emptyDescription"
          >
            <template #actions>
              <el-button :icon="Refresh" @click="loadList">重新加载</el-button>
            </template>
          </PageEmpty>
        </template>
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

    <!-- 内容详情 -->
    <NoteDetailDialog v-model="detailVisible" :note="detailNote" />

    <!-- 审核通过：立即发布 / 定时发布 -->
    <el-dialog v-model="approveDialog.visible" title="审核通过" width="520px">
      <p class="reject-subtitle">
        你正在通过内容「<b>{{ approveDialog.title }}</b>」，可以立即发布，也可以指定时间由系统自动上线。
      </p>
      <el-radio-group v-model="approveDialog.mode">
        <el-radio value="now">立即发布</el-radio>
        <el-radio value="scheduled">定时发布</el-radio>
      </el-radio-group>
      <el-form-item v-if="approveDialog.mode === 'scheduled'" label="上线时间" required class="scheduled-item">
        <el-date-picker
          v-model="approveDialog.scheduledAt"
          type="datetime"
          placeholder="选择晚于当前时间的上线时间"
          value-format="YYYY-MM-DDTHH:mm:ssZ"
          :disabled-date="disablePastDate"
          style="width: 100%"
        />
      </el-form-item>
      <template #footer>
        <el-button @click="approveDialog.visible = false">取消</el-button>
        <el-button type="success" :loading="approveDialog.submitting" @click="submitApprove">
          {{ approveDialog.mode === 'scheduled' ? '确认排期' : '确认发布' }}
        </el-button>
      </template>
    </el-dialog>

    <!-- 驳回弹框 -->
    <el-dialog v-model="rejectDialog.visible" title="驳回审核" width="520px">
      <p class="reject-subtitle">
        你正在驳回内容「<b>{{ rejectDialog.title }}</b>」，作者看到驳回原因后可以继续编辑并重新提交。
      </p>
      <el-form-item label="驳回原因" required>
        <el-input
          v-model="rejectDialog.reason"
          type="textarea"
          :rows="4"
          placeholder="请填写具体的驳回原因，作者会直接看到这条说明"
          maxlength="500"
          show-word-limit
        />
      </el-form-item>
      <template #footer>
        <el-button @click="rejectDialog.visible = false">取消</el-button>
        <el-button type="danger" :loading="rejectDialog.submitting" @click="handleReject">确认驳回</el-button>
      </template>
    </el-dialog>

    <!-- 审核历史弹层（复用内容管理的 fetchNoteReviews 接口） -->
    <el-dialog v-model="reviewDialog.visible" :title="reviewDialog.title" width="620px" top="8vh">
      <el-timeline v-loading="reviewDialog.loading">
        <el-timeline-item
          v-for="(item, index) in reviewDialog.items"
          :key="item.id || index"
          :timestamp="formatTime(item.created_at)"
          placement="top"
          :type="reviewItemType(item)"
        >
          <div class="review-timeline-main">
            <el-tag :type="reviewItemTagType(item)" size="small">{{ reviewActionLabel(item.action) }}</el-tag>
            <span class="review-status-change" v-if="item.from_status || item.to_status">
              {{ item.from_status ? statusLabel(item.from_status) : '—' }}
              <el-icon class="change-arrow"><ArrowRight /></el-icon>
              {{ item.to_status ? statusLabel(item.to_status) : '—' }}
            </span>
          </div>
          <div class="review-timeline-sub">
            <span class="reviewer">{{ item.reviewer_display }}</span>
            <span v-if="item.reason" class="reason">「{{ item.reason }}」</span>
          </div>
        </el-timeline-item>
      </el-timeline>
      <el-empty v-if="!reviewDialog.loading && !reviewDialog.items.length" description="暂无审核记录" />
    </el-dialog>

    <!-- 审核统计：我的处理量与团队排行 -->
    <el-dialog v-model="statsDialog.visible" title="审核统计" width="560px">
      <div v-loading="statsDialog.loading">
        <el-descriptions :column="4" border>
          <el-descriptions-item label="今日">{{ statsDialog.mine.today }}</el-descriptions-item>
          <el-descriptions-item label="累计">{{ statsDialog.mine.total }}</el-descriptions-item>
          <el-descriptions-item label="通过">{{ statsDialog.mine.approved }}</el-descriptions-item>
          <el-descriptions-item label="驳回">{{ statsDialog.mine.rejected }}</el-descriptions-item>
        </el-descriptions>

        <h4 class="stats-title">团队处理量</h4>
        <el-table :data="statsDialog.team" size="small" border>
          <el-table-column prop="name" label="审核员" />
          <el-table-column prop="processed" label="处理量" width="100" align="center" />
        </el-table>
        <el-empty
          v-if="!statsDialog.loading && !statsDialog.team.length"
          description="暂无统计数据"
          :image-size="60"
        />
      </div>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowDown, ArrowRight, DataLine, Refresh, Search } from '@element-plus/icons-vue'
import { ElMessage } from 'element-plus/es/components/message/index'
import { ElMessageBox } from 'element-plus/es/components/message-box/index'
import {
  approveReview,
  batchReview,
  fetchReviewDetail,
  fetchReviewQueue,
  fetchReviewStats,
  rejectReview
} from '@/api/review'
import { fetchNoteReviews } from '@/api/note'
import NoteDetailDialog from '@/components/NoteDetailDialog.vue'
import PageEmpty from '@/components/PageEmpty.vue'
import { useTodoStore } from '@/stores/todo'
import { formatTime } from '@/utils/format'
import { matchesRouteQuery, queryBoolean, queryNumber, queryString, toRouteQuery } from '@/utils/query'
import { useWideScreen } from '@/utils/responsive'
import type { AdminNote, NoteStatus, ReviewQueueItem, ReviewRecord, ReviewStats } from '@/types'

const loading = ref(false)
const list = ref<ReviewQueueItem[]>([])
const total = ref(0)
const pendingCount = ref(0) // 待审核 tab 右边角标
const tableRef = ref()
const selected = ref<ReviewQueueItem[]>([])
const selectedIds = computed(() => selected.value.map((row) => row.id))
const summary = ref({ pending: 0, overdue: 0 })
const slaHours = ref(24)
// 内容详情弹层：审核队列只返回摘要，需要按 id 拉完整正文
const detailVisible = ref(false)
const detailNote = ref<AdminNote | null>(null)

const activeScope = ref<'pending' | 'all' | 'my'>('pending')

const query = reactive({
  page: 1,
  per_page: 10,
  keyword: '',
  channel: undefined as string | undefined,
  status: undefined as NoteStatus | undefined,
  overdue: false
})

const channels = ref<string[]>([])

const route = useRoute()
const router = useRouter()
const todoStore = useTodoStore()
// 窄屏隐藏「上次动作」列，优先保证标题、状态与操作列可读
const { isWide } = useWideScreen()

/** 空态文案：待审队列为空与筛选无结果是两种状态 */
const emptyTitle = computed(() => {
  if (query.keyword || query.channel || query.status || query.overdue) return '没有符合条件的审核记录'
  return activeScope.value === 'pending' ? '待审核队列已清空' : '暂无审核记录'
})

const emptyDescription = computed(() => {
  if (query.keyword || query.channel || query.status || query.overdue) return '换个关键词或筛选条件试试'
  return activeScope.value === 'pending' ? '新的内容提交后会出现在这里' : '审核过的内容会在这里留下记录'
})

/** 把当前 tab 与筛选整理成地址栏参数 */
function buildRouteQuery() {
  return toRouteQuery(
    {
      scope: activeScope.value,
      keyword: query.keyword,
      channel: query.channel,
      status: query.status,
      overdue: query.overdue ? 1 : undefined,
      page: query.page,
      per_page: query.per_page
    },
    { scope: 'pending', page: 1, per_page: 10 }
  )
}

function syncRouteQuery() {
  const next = buildRouteQuery()
  if (!matchesRouteQuery(route.query, next)) {
    router.replace({ query: next })
  }
}

/** 从地址栏还原 tab 与筛选 */
function restoreFromRoute() {
  const scope = queryString(route.query, 'scope')
  activeScope.value = scope === 'all' || scope === 'my' ? scope : 'pending'
  query.keyword = queryString(route.query, 'keyword') ?? ''
  query.channel = queryString(route.query, 'channel')
  const status = queryString(route.query, 'status')
  query.status = statusOptions.some((item) => item.value === status) ? (status as NoteStatus) : undefined
  query.overdue = queryBoolean(route.query, 'overdue') ?? false
  query.page = queryNumber(route.query, 'page') ?? 1
  query.per_page = queryNumber(route.query, 'per_page') ?? 10
}

const statusOptions: { label: string; value: NoteStatus }[] = [
  { label: '草稿', value: 'draft' },
  { label: '待审', value: 'pending' },
  { label: '已排期', value: 'scheduled' },
  { label: '已发布', value: 'published' },
  { label: '已下架', value: 'archived' },
  { label: '已驳回', value: 'rejected' }
]

const STATUS_MAP: Record<NoteStatus, { label: string; type: 'info' | 'warning' | 'success' | 'danger' }> = {
  draft: { label: '草稿', type: 'info' },
  pending: { label: '待审', type: 'warning' },
  scheduled: { label: '已排期', type: 'warning' },
  published: { label: '已发布', type: 'success' },
  archived: { label: '已下架', type: 'danger' },
  rejected: { label: '已驳回', type: 'danger' }
}
function statusLabel(status?: NoteStatus | null) {
  if (!status) return '—'
  return STATUS_MAP[status]?.label ?? status
}
function statusType(status?: NoteStatus | null) {
  if (!status) return 'info'
  return STATUS_MAP[status]?.type ?? 'info'
}

const ACTION_LABELS: Record<string, string> = {
  submit: '提交审核',
  approve: '审核通过',
  reject: '审核驳回',
  withdraw: '作者撤回',
  auto_pending: '内容已更新，自动重新审核',
  archive: '强制下架',
  restore: '重新发布',
  force_publish: '管理员强制发布',
  schedule_publish: '定时发布上线',
  unschedule: '取消排期'
}
function actionLabel(action?: string) {
  if (!action) return ''
  return ACTION_LABELS[action] ?? action
}
function actionTagType(action: string) {
  if (action === 'reject' || action === 'archive') return 'danger'
  if (action === 'approve' || action === 'restore' || action === 'force_publish' || action === 'schedule_publish') return 'success'
  if (action === 'auto_pending') return 'warning'
  return 'info'
}

function reviewActionLabel(action: string) {
  return ACTION_LABELS[action] ?? action
}
function reviewItemType(item: ReviewRecord) {
  if (item.action === 'reject' || item.action === 'archive') return 'danger'
  if (item.action === 'approve' || item.action === 'restore' || item.action === 'force_publish' || item.action === 'schedule_publish') return 'success'
  if (item.action === 'auto_pending') return 'warning'
  return 'primary'
}
function reviewItemTagType(item: ReviewRecord) {
  if (item.action === 'reject' || item.action === 'archive') return 'danger'
  if (item.action === 'approve' || item.action === 'restore' || item.action === 'force_publish' || item.action === 'schedule_publish') return 'success'
  return 'warning'
}

// 审核通过弹框：立即发布 / 定时发布
const approveDialog = reactive<{
  visible: boolean
  id: number
  title: string
  mode: 'now' | 'scheduled'
  scheduledAt: string
  submitting: boolean
}>({
  visible: false,
  id: 0,
  title: '',
  mode: 'now',
  scheduledAt: '',
  submitting: false
})

// 驳回弹框状态
const rejectDialog = reactive<{
  visible: boolean
  id: number
  title: string
  reason: string
  submitting: boolean
}>({
  visible: false,
  id: 0,
  title: '',
  reason: '',
  submitting: false
})

// 审核历史弹层
const reviewDialog = reactive<{
  visible: boolean
  loading: boolean
  title: string
  items: ReviewRecord[]
}>({
  visible: false,
  loading: false,
  title: '',
  items: []
})

// 审核统计弹层
const statsDialog = reactive<{
  visible: boolean
  loading: boolean
  mine: ReviewStats['mine']
  team: ReviewStats['team']
}>({
  visible: false,
  loading: false,
  mine: { today: 0, total: 0, approved: 0, rejected: 0 },
  team: []
})

function currentScopeParam() {
  return activeScope.value === 'pending' ? 'pending' : activeScope.value === 'my' ? 'my' : 'all'
}

async function loadList() {
  loading.value = true
  try {
    const result = await fetchReviewQueue({
      page: query.page,
      per_page: query.per_page,
      keyword: query.keyword || undefined,
      channel: query.channel,
      status: query.status,
      scope: currentScopeParam(),
      overdue: query.overdue || undefined
    })
    list.value = result.items
    channels.value = result.channels
    total.value = result.meta.total
    summary.value = result.summary
    slaHours.value = result.sla_hours
    // 勾选跨页保留，地址栏同步当前 tab 与筛选
    syncRouteQuery()
  } finally {
    loading.value = false
  }
}

async function loadPendingCount() {
  // 只拉一条待审看 total 当角标
  try {
    const result = await fetchReviewQueue({ scope: 'pending', page: 1, per_page: 1 })
    pendingCount.value = result.meta.total
  } catch {
    pendingCount.value = 0
  }
}

function handleScopeChange() {
  query.page = 1
  query.status = undefined
  query.overdue = false
  loadList()
}
function handleSearch() {
  query.page = 1
  loadList()
}
function handleReset() {
  query.keyword = ''
  query.channel = undefined
  query.status = undefined
  query.overdue = false
  handleSearch()
}

function isSelectable(row: ReviewQueueItem) {
  return row.status === 'pending'
}

function rowClassName({ row }: { row: ReviewQueueItem }) {
  return row.overdue ? 'overdue-row' : ''
}

function handleSelectionChange(rows: ReviewQueueItem[]) {
  selected.value = rows
}

/** 操作列「更多」下拉 */
function handleRowCommand(row: ReviewQueueItem, command: string) {
  if (command === 'history') openNoteHistory(row)
}

/** 列表 + 角标一起刷新，并清空勾选 */
async function refresh() {
  tableRef.value?.clearSelection()
  await Promise.all([loadList(), loadPendingCount()])
  // 处理完审核后同步顶栏待办与侧栏徽标
  todoStore.refresh()
}

async function handleBatchApprove() {
  const count = selectedIds.value.length
  if (!count) return

  const confirmed = await ElMessageBox.confirm(`确认批量通过选中的 ${count} 条内容？通过后会正式发布。`, '批量通过', {
    type: 'success',
    confirmButtonText: '通过',
    cancelButtonText: '取消'
  }).catch(() => false)
  if (!confirmed) return

  const result = await batchReview(selectedIds.value, 'approve')
  ElMessage.success(`已通过 ${result.processed} 条${result.skipped ? `，跳过 ${result.skipped} 条` : ''}`)
  await refresh()
}

async function handleBatchReject() {
  const count = selectedIds.value.length
  if (!count) return

  const { value } = await ElMessageBox.prompt(`请输入批量驳回 ${count} 条内容的原因，作者会直接看到`, '批量驳回', {
    inputType: 'textarea',
    inputPlaceholder: '请填写具体的驳回原因',
    inputValidator: (val) => (val && val.trim() ? true : '请填写驳回原因'),
    confirmButtonText: '确认驳回',
    cancelButtonText: '取消'
  }).catch(() => ({ value: '' }))
  if (!value) return

  const result = await batchReview(selectedIds.value, 'reject', value.trim())
  ElMessage.success(`已驳回 ${result.processed} 条${result.skipped ? `，跳过 ${result.skipped} 条` : ''}`)
  await refresh()
}

async function openStats() {
  statsDialog.visible = true
  statsDialog.loading = true
  try {
    const result = await fetchReviewStats()
    statsDialog.mine = result.mine
    statsDialog.team = result.team
  } catch {
    statsDialog.team = []
  } finally {
    statsDialog.loading = false
  }
}

function handleApprove(row: ReviewQueueItem) {
  approveDialog.id = row.id
  approveDialog.title = row.title
  approveDialog.mode = 'now'
  approveDialog.scheduledAt = ''
  approveDialog.visible = true
}

/** 只允许选择今天及以后，具体时间在提交时再校验是否晚于当前 */
function disablePastDate(date: Date) {
  const today = new Date()
  today.setHours(0, 0, 0, 0)
  return date.getTime() < today.getTime()
}

async function submitApprove() {
  let scheduledAt: string | undefined
  if (approveDialog.mode === 'scheduled') {
    if (!approveDialog.scheduledAt) {
      ElMessage.warning('请选择定时发布时间')
      return
    }
    if (new Date(approveDialog.scheduledAt).getTime() <= Date.now()) {
      ElMessage.warning('定时发布时间必须晚于当前时间')
      return
    }
    scheduledAt = approveDialog.scheduledAt
  }

  approveDialog.submitting = true
  try {
    await approveReview(approveDialog.id, scheduledAt)
    ElMessage.success(scheduledAt ? '已通过并排期，到点自动发布' : '已通过，内容已发布')
    approveDialog.visible = false
    await refresh()
  } finally {
    approveDialog.submitting = false
  }
}

/** 查看完整内容：审核队列只有摘要，按 id 拉取正文与分段 */
async function openDetail(row: ReviewQueueItem) {
  detailNote.value = await fetchReviewDetail(row.id)
  detailVisible.value = true
}

function openReject(row: ReviewQueueItem) {
  rejectDialog.id = row.id
  rejectDialog.title = row.title
  rejectDialog.reason = ''
  rejectDialog.visible = true
}

async function handleReject() {
  const reason = rejectDialog.reason.trim()
  if (!reason) {
    ElMessage.warning('请填写驳回原因')
    return
  }
  rejectDialog.submitting = true
  try {
    await rejectReview(rejectDialog.id, reason)
    ElMessage.success('已驳回，作者会看到你的原因')
    rejectDialog.visible = false
    await refresh()
  } finally {
    rejectDialog.submitting = false
  }
}

async function openNoteHistory(row: ReviewQueueItem) {
  reviewDialog.visible = true
  reviewDialog.loading = true
  reviewDialog.title = `${row.title} · 审核历史`
  try {
    const result = await fetchNoteReviews(row.id)
    reviewDialog.items = result.items
  } catch {
    reviewDialog.items = []
  } finally {
    reviewDialog.loading = false
  }
}

// 切换 tab 时刷新角标
watch(activeScope, (val) => {
  if (val === 'pending') {
    loadPendingCount()
  }
})

// 全局搜索跳转或浏览器前进后退时，按新的地址栏参数重新加载
watch(
  () => route.query,
  () => {
    if (route.path !== '/content/review') return
    if (matchesRouteQuery(route.query, buildRouteQuery())) return
    restoreFromRoute()
    loadList()
  }
)

onMounted(() => {
  restoreFromRoute()
  loadList()
  loadPendingCount()
})
</script>

<style scoped>
.review-summary {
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
}
.summary-chip--danger {
  background: var(--el-color-danger-light-9);
  color: var(--el-color-danger);
}
.summary-label {
  font-size: 13px;
}
.summary-value {
  font-size: 20px;
  font-weight: 700;
}
.overdue-check {
  margin-left: 8px;
}
.stats-title {
  margin: 18px 0 10px;
  color: var(--el-text-color-primary);
  font-size: 14px;
}
:deep(.overdue-row) > td {
  background: var(--el-color-danger-light-9) !important;
}
.review-tabs {
  margin-bottom: 14px;
}
.tab-badge {
  margin-left: 6px;
}
.cover-thumb {
  width: 56px;
  height: 56px;
  border-radius: 10px;
  display: block;
  object-fit: cover;
  border: 1px solid var(--c-line);
  background: var(--c-surface);
}
.muted {
  color: var(--c-ink-3);
  font-size: 12px;
}

/* 操作列「更多」：和前面的文字按钮保持同样的间距 */
.more-trigger {
  margin-left: 12px;
}

.more-arrow {
  margin-left: 2px;
  font-size: 12px;
}
.last-action {
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.pending-since {
  font-size: 12px;
  color: var(--c-ink-3);
}
.reason-text {
  display: inline-block;
  max-width: 280px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  color: var(--el-color-danger);
  font-size: 13px;
}
.reject-subtitle {
  margin-bottom: 12px;
  font-size: 13px;
  color: var(--el-text-color-secondary);
}
.reject-subtitle b {
  color: var(--el-text-color-primary);
}
.scheduled-item {
  margin-top: 16px;
}
.review-timeline-main {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 4px;
}
.review-status-change {
  font-size: 13px;
  color: var(--el-text-color-regular);
  display: inline-flex;
  align-items: center;
  gap: 4px;
}
.change-arrow {
  font-size: 13px;
  color: var(--el-text-color-secondary);
}
.review-timeline-sub {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}
.review-timeline-sub .reviewer {
  margin-right: 8px;
}
.review-timeline-sub .reason {
  color: var(--el-color-danger);
}
</style>
