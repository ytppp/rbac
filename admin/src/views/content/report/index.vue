<template>
  <div class="page-container">
    <div class="page-card">
      <div class="table-toolbar">
        <el-select v-model="query.status" placeholder="全部状态" clearable style="width: 140px">
          <el-option label="待处理" value="pending" />
          <el-option label="已处理" value="resolved" />
          <el-option label="已忽略" value="ignored" />
        </el-select>
        <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
        <el-button :icon="Refresh" @click="handleReset">重置</el-button>
        <el-button v-perm="'content:report:list'" :icon="Download" :loading="exporting" @click="handleExport">
          导出 CSV
        </el-button>
      </div>

      <el-table v-loading="loading" :data="list" border stripe>
        <el-table-column prop="id" label="ID" width="70" />
        <el-table-column label="举报对象" min-width="240">
          <template #default="{ row }">
            <template v-if="row.comment">
              <p class="m-0 font-600">评论：{{ row.comment.content }}</p>
              <span class="muted">来自《{{ row.comment.note_title || '未知内容' }}》</span>
            </template>
            <template v-else-if="row.note">
              <p class="m-0 font-600">{{ row.note.title }}</p>
              <span class="muted">内容状态：{{ noteStatusText(row.note.status) }}</span>
            </template>
          </template>
        </el-table-column>
        <el-table-column label="举报原因" width="120">
          <template #default="{ row }">{{ reasonText(row.reason) }}</template>
        </el-table-column>
        <el-table-column prop="detail" label="补充说明" min-width="160" show-overflow-tooltip />
        <el-table-column label="举报人" width="120">
          <template #default="{ row }">{{ row.reporter.name }}</template>
        </el-table-column>
        <el-table-column label="状态" width="100">
          <template #default="{ row }">
            <el-tag size="small" :type="row.status === 'pending' ? 'warning' : 'info'">
              {{ statusText(row.status) }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="举报时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="160" fixed="right">
          <template #default="{ row }">
            <el-button link type="primary" @click="openDetail(row)">详情</el-button>
            <el-button
              v-if="row.status === 'pending'"
              v-perm="'content:report:handle'"
              link
              type="danger"
              @click="openHandle(row)"
            >
              处理
            </el-button>
            <span v-else class="muted">已处理</span>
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

    <!-- 举报详情：展示被举报内容全文 -->
    <el-dialog v-model="detailVisible" title="举报详情" width="720px">
      <template v-if="detail">
        <el-descriptions :column="2" border>
          <el-descriptions-item label="举报原因">{{ reasonText(detail.reason) }}</el-descriptions-item>
          <el-descriptions-item label="状态">{{ statusText(detail.status) }}</el-descriptions-item>
          <el-descriptions-item label="举报人">{{ detail.reporter.name }}</el-descriptions-item>
          <el-descriptions-item label="举报时间">{{ formatTime(detail.created_at) }}</el-descriptions-item>
          <el-descriptions-item label="补充说明" :span="2">{{ detail.detail || '—' }}</el-descriptions-item>
          <el-descriptions-item v-if="detail.handler" label="处理人">{{ detail.handler.name }}</el-descriptions-item>
          <el-descriptions-item v-if="detail.handled_at" label="处理时间">
            {{ formatTime(detail.handled_at) }}
          </el-descriptions-item>
        </el-descriptions>

        <template v-if="detail.note">
          <h4 class="detail-title">被举报内容</h4>
          <el-descriptions :column="2" border>
            <el-descriptions-item label="标题" :span="2">{{ detail.note.title }}</el-descriptions-item>
            <el-descriptions-item label="频道">{{ detail.note.channel }}</el-descriptions-item>
            <el-descriptions-item label="作者">{{ detail.note.author_name }}</el-descriptions-item>
            <el-descriptions-item label="状态">{{ noteStatusText(detail.note.status) }}</el-descriptions-item>
            <el-descriptions-item label="发布时间">{{ formatTime(detail.note.created_at) }}</el-descriptions-item>
          </el-descriptions>

          <div class="detail-block">
            <el-image
              v-if="detail.note.cover_url"
              :src="detail.note.cover_url"
              fit="cover"
              class="detail-cover"
            />
            <p class="detail-body">{{ detail.note.content || '（无正文）' }}</p>
            <pre v-if="detail.note.sections" class="detail-pre">{{ sectionsText(detail.note.sections) }}</pre>
          </div>
        </template>

        <template v-else-if="detail.comment">
          <h4 class="detail-title">被举报评论</h4>
          <el-descriptions :column="2" border>
            <el-descriptions-item label="评论作者">{{ detail.comment.author?.name || '—' }}</el-descriptions-item>
            <el-descriptions-item label="所属内容">{{ detail.comment.note_title || '—' }}</el-descriptions-item>
            <el-descriptions-item label="评论内容" :span="2">{{ detail.comment.content }}</el-descriptions-item>
          </el-descriptions>
        </template>
      </template>
    </el-dialog>

    <!-- 处理举报：选择明确处置动作 -->
    <el-dialog v-model="handleVisible" title="处理举报" width="540px">
      <template v-if="handling">
        <el-alert
          :closable="false"
          type="info"
          class="handle-tip"
          :title="handling.comment
            ? `举报评论：${handling.comment.content}`
            : `举报内容：${handling.note?.title || '-'}`"
        />

        <el-form label-width="90px" class="handle-form">
          <el-form-item label="处置方式">
            <el-radio-group v-model="disposition">
              <el-radio v-for="item in dispositionOptions" :key="item.value" :value="item.value">
                {{ item.label }}
              </el-radio>
            </el-radio-group>
          </el-form-item>
          <el-form-item label="处理备注">
            <el-input
              v-model="remark"
              type="textarea"
              :rows="3"
              maxlength="200"
              show-word-limit
              placeholder="可选，记录处理说明"
            />
          </el-form-item>
        </el-form>
      </template>

      <template #footer>
        <el-button @click="handleVisible = false">取消</el-button>
        <el-button type="primary" :loading="submitting" @click="submitHandle">确定</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { ElMessage } from 'element-plus/es/components/message/index'
import { ElMessageBox } from 'element-plus/es/components/message-box/index'
import { Download, Refresh, Search } from '@element-plus/icons-vue'
import { fetchReports, handleReport, type AdminReport, type ReportDisposition } from '@/api/report'
import { exportReportsCsv } from '@/api/export'
import { useTodoStore } from '@/stores/todo'
import { formatTime } from '@/utils/format'

const todoStore = useTodoStore()
const loading = ref(false)
const exporting = ref(false)
const submitting = ref(false)
const list = ref<AdminReport[]>([])
const total = ref(0)

const query = reactive({
  page: 1,
  per_page: 10,
  status: undefined as string | undefined
})

const detailVisible = ref(false)
const detail = ref<AdminReport | null>(null)

const handleVisible = ref(false)
const handling = ref<AdminReport | null>(null)
const disposition = ref<ReportDisposition>('reject')
const remark = ref('')

const REASON_TEXT: Record<string, string> = {
  spam: '垃圾信息',
  ads: '广告营销',
  abuse: '辱骂或攻击',
  copyright: '侵权内容',
  other: '其他'
}

const STATUS_TEXT: Record<string, string> = {
  pending: '待处理',
  resolved: '已处理',
  ignored: '已忽略'
}

const NOTE_STATUS_TEXT: Record<string, string> = {
  draft: '草稿',
  pending: '待审',
  published: '已发布',
  archived: '已下架',
  rejected: '已驳回'
}

/** 处置方式随举报对象变化：评论举报可删评，内容举报可下架 */
const dispositionOptions = computed<{ value: ReportDisposition, label: string }[]>(() => {
  if (handling.value?.comment) {
    return [
      { value: 'delete_comment', label: '删除评论' },
      { value: 'warn_author', label: '警告作者' },
      { value: 'ban_user', label: '封禁用户' },
      { value: 'reject', label: '驳回举报' }
    ]
  }

  return [
    { value: 'archive_note', label: '下架内容' },
    { value: 'warn_author', label: '警告作者' },
    { value: 'ban_user', label: '封禁用户' },
    { value: 'reject', label: '驳回举报' }
  ]
})

function reasonText(reason: string) {
  return REASON_TEXT[reason] ?? reason
}

function statusText(status: string) {
  return STATUS_TEXT[status] ?? status
}

function noteStatusText(status: string) {
  return NOTE_STATUS_TEXT[status] ?? status
}

function sectionsText(value: unknown) {
  if (!value) return '—'
  if (typeof value === 'string') {
    try {
      return JSON.stringify(JSON.parse(value), null, 2)
    } catch {
      return value
    }
  }
  return JSON.stringify(value, null, 2)
}

async function loadList() {
  loading.value = true
  try {
    const result = await fetchReports({
      page: query.page,
      per_page: query.per_page,
      status: query.status
    })
    list.value = result.items
    total.value = result.meta.total
  } finally {
    loading.value = false
  }
}

function handleSearch() {
  query.page = 1
  loadList()
}

/** 按当前筛选条件导出举报 CSV */
async function handleExport() {
  exporting.value = true
  try {
    await exportReportsCsv({ status: query.status })
    ElMessage.success('导出已开始')
  } finally {
    exporting.value = false
  }
}

function handleReset() {
  query.status = undefined
  handleSearch()
}

function openDetail(row: AdminReport) {
  detail.value = row
  detailVisible.value = true
}

function openHandle(row: AdminReport) {
  handling.value = row
  disposition.value = row.comment ? 'delete_comment' : 'archive_note'
  remark.value = ''
  handleVisible.value = true
}

async function submitHandle() {
  if (!handling.value) return

  if (disposition.value === 'ban_user') {
    const confirmed = await ElMessageBox.confirm(
      '封禁后该用户将无法登录，确定继续吗？',
      '封禁用户',
      { type: 'warning', confirmButtonText: '封禁', cancelButtonText: '取消' }
    ).catch(() => false)
    if (!confirmed) return
  }

  submitting.value = true
  try {
    await handleReport(handling.value.id, {
      disposition: disposition.value,
      remark: remark.value || undefined
    })
    ElMessage.success('举报已处理')
    handleVisible.value = false
    loadList()
    // 处理完举报后同步顶栏待办与侧栏徽标
    todoStore.refresh()
  } catch {
    // 错误提示已统一处理
  } finally {
    submitting.value = false
  }
}

onMounted(loadList)
</script>

<style scoped>
.detail-title {
  margin: 20px 0 10px;
  color: var(--el-text-color-primary);
  font-size: 14px;
}

.detail-block {
  margin-top: 12px;
}

.detail-cover {
  width: 100%;
  max-height: 260px;
  border-radius: 10px;
}

.detail-body {
  margin: 12px 0 0;
  color: var(--el-text-color-regular);
  font-size: 13px;
  line-height: 1.7;
  white-space: pre-wrap;
}

.detail-pre {
  margin: 12px 0 0;
  padding: 12px;
  max-height: 220px;
  overflow: auto;
  border-radius: 10px;
  background: var(--el-fill-color-light);
  color: var(--el-text-color-secondary);
  font-size: 12px;
  line-height: 1.6;
}

.handle-tip {
  margin-bottom: 16px;
}

.handle-form {
  margin-top: 4px;
}
</style>
