<template>
  <div class="page-container">
    <div class="page-card">
      <div class="table-toolbar">
        <div class="hint">全员公告会投递给所有启用账号；指定用户消息只投递给该用户。</div>
        <div class="spacer" />
        <el-button :icon="Refresh" @click="loadList">刷新</el-button>
        <el-button v-perm="'system:message:send'" type="primary" :icon="Promotion" @click="openSend">
          发送消息
        </el-button>
      </div>

      <el-table v-loading="loading" :data="list" border stripe>
        <el-table-column prop="id" label="ID" width="70" />
        <el-table-column prop="title" label="标题" min-width="200" show-overflow-tooltip />
        <el-table-column label="类型" width="110">
          <template #default="{ row }">
            <el-tag size="small" :type="row.target === 'all' ? 'warning' : 'info'">
              {{ row.target === 'all' ? '全员公告' : '指定用户' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="接收人" min-width="180">
          <template #default="{ row }">
            <span v-if="row.user">{{ row.user.name }}（{{ row.user.email }}）</span>
            <span v-else class="muted">全部启用用户</span>
          </template>
        </el-table-column>
        <el-table-column prop="recipients_count" label="投递人数" width="100" />
        <el-table-column label="发送人" width="120">
          <template #default="{ row }">{{ row.sender?.name || '—' }}</template>
        </el-table-column>
        <el-table-column label="发送时间" width="180">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="100" fixed="right">
          <template #default="{ row }">
            <el-button link type="primary" @click="openDetail(row)">查看</el-button>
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

    <FormDrawer
      v-model="sendVisible"
      title="发送公告 / 站内信"
      size="md"
      submit-text="发送"
      :loading="submitting"
      :dirty="sendDirty"
      @submit="handleSend"
      @closed="resetSend"
    >
      <el-form ref="formRef" :model="form" :rules="rules" label-width="90px">
        <el-form-item label="发送范围" prop="target">
          <el-radio-group v-model="form.target">
            <el-radio value="all">全员公告</el-radio>
            <el-radio value="user">指定用户</el-radio>
          </el-radio-group>
        </el-form-item>
        <el-form-item v-if="form.target === 'user'" label="接收用户" prop="user_id">
          <el-select
            v-model="form.user_id"
            filterable
            remote
            clearable
            :remote-method="searchUsers"
            :loading="userLoading"
            placeholder="输入昵称或邮箱搜索"
            style="width: 100%"
          >
            <el-option
              v-for="user in userOptions"
              :key="user.id"
              :label="`${user.name}（${user.email}）`"
              :value="user.id"
            />
          </el-select>
        </el-form-item>
        <el-form-item label="标题" prop="title">
          <el-input v-model="form.title" maxlength="80" show-word-limit placeholder="例如：社区规范更新通知" />
        </el-form-item>
        <el-form-item label="内容" prop="body">
          <el-input
            v-model="form.body"
            type="textarea"
            :rows="6"
            maxlength="2000"
            show-word-limit
            placeholder="支持换行，发送后展示在用户站内信"
          />
        </el-form-item>
      </el-form>
    </FormDrawer>

    <el-dialog v-model="detailVisible" :title="detail?.title || '消息详情'" width="560px">
      <template v-if="detail">
        <div class="detail-meta">
          <el-tag size="small" :type="detail.target === 'all' ? 'warning' : 'info'">
            {{ detail.target === 'all' ? '全员公告' : '指定用户' }}
          </el-tag>
          <span>投递 {{ detail.recipients_count }} 人</span>
          <span>{{ formatTime(detail.created_at) }}</span>
        </div>
        <div class="detail-body">{{ detail.body }}</div>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { ElMessage } from 'element-plus/es/components/message/index'
import type { FormInstance, FormRules } from 'element-plus'
import { Promotion, Refresh } from '@element-plus/icons-vue'
import {
  createAnnouncement,
  fetchAnnouncements,
  searchAnnouncementUsers,
  type AnnouncementItem,
  type AnnouncementTarget,
  type AnnouncementUser
} from '@/api/announcement'
import FormDrawer from '@/components/FormDrawer.vue'
import { formatTime } from '@/utils/format'

const loading = ref(false)
const submitting = ref(false)
const sendVisible = ref(false)
const detailVisible = ref(false)
const detail = ref<AnnouncementItem | null>(null)
const list = ref<AnnouncementItem[]>([])
const total = ref(0)
const userLoading = ref(false)
const userOptions = ref<AnnouncementUser[]>([])

const query = reactive({ page: 1, per_page: 10 })

const formRef = ref<FormInstance>()
const form = reactive({
  target: 'all' as AnnouncementTarget,
  user_id: undefined as number | undefined,
  title: '',
  body: ''
})

const rules: FormRules = {
  target: [{ required: true, message: '请选择发送范围', trigger: 'change' }],
  user_id: [{ required: true, message: '请选择接收用户', trigger: 'change' }],
  title: [
    { required: true, message: '请输入标题', trigger: 'blur' },
    { max: 80, message: '标题最多 80 个字', trigger: 'blur' }
  ],
  body: [
    { required: true, message: '请输入内容', trigger: 'blur' },
    { max: 2000, message: '内容最多 2000 个字', trigger: 'blur' }
  ]
}

// 标题 / 内容 / 指定用户任一有值即视为未保存修改
const sendDirty = computed(() =>
  Boolean(form.title.trim() || form.body.trim() || (form.target === 'user' && form.user_id))
)

async function loadList() {
  loading.value = true
  try {
    const result = await fetchAnnouncements({ page: query.page, per_page: query.per_page })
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

function openSend() {
  sendVisible.value = true
  searchUsers('')
}

function resetSend() {
  formRef.value?.resetFields()
  form.target = 'all'
  form.user_id = undefined
  form.title = ''
  form.body = ''
}

async function searchUsers(keyword: string) {
  userLoading.value = true
  try {
    const result = await searchAnnouncementUsers(keyword)
    userOptions.value = result.items
  } finally {
    userLoading.value = false
  }
}

async function handleSend() {
  if (!formRef.value) return

  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    const result = await createAnnouncement({
      title: form.title.trim(),
      body: form.body.trim(),
      target: form.target,
      user_id: form.target === 'user' ? form.user_id : undefined
    })
    ElMessage.success(`发送成功，已投递 ${result.recipients_count} 人`)
    sendVisible.value = false
    loadList()
  } finally {
    submitting.value = false
  }
}

function openDetail(row: AnnouncementItem) {
  detail.value = row
  detailVisible.value = true
}

onMounted(loadList)
</script>

<style scoped>
.detail-meta {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 16px;
  color: var(--el-text-color-secondary);
  font-size: 13px;
}

.detail-body {
  padding: 16px;
  border-radius: 12px;
  background: var(--c-surface);
  white-space: pre-wrap;
  line-height: 1.8;
  color: var(--el-text-color-primary);
}
</style>
