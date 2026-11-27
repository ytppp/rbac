<template>
  <div class="page-container">
    <div class="page-card">
      <div class="table-toolbar">
        <el-input
          v-model="query.keyword"
          placeholder="搜索敏感词"
          clearable
          style="width: 220px"
          @keyup.enter="handleSearch"
        />
        <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
        <el-button :icon="Refresh" @click="handleReset">重置</el-button>

        <div class="spacer" />

        <el-button v-perm="'system:sensitive_word:create'" type="primary" :icon="Plus" @click="openCreate">
          新增敏感词
        </el-button>
      </div>

      <el-alert
        class="mb-4"
        type="info"
        :closable="false"
        show-icon
        title="内容标题、正文、分段与评论命中敏感词后，会自动替换为 ***"
      />

      <el-table v-loading="loading" :data="list" border stripe>
        <el-table-column prop="id" label="ID" width="80" />
        <el-table-column prop="word" label="敏感词" min-width="220" show-overflow-tooltip />
        <el-table-column label="状态" width="100">
          <template #default="{ row }">
            <el-switch
              v-perm="'system:sensitive_word:update'"
              :model-value="row.enabled"
              @change="toggleEnabled(row)"
            />
          </template>
        </el-table-column>
        <el-table-column label="创建时间" width="180">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="100" fixed="right">
          <template #default="{ row }">
            <el-button v-perm="'system:sensitive_word:delete'" link type="danger" @click="handleDelete(row)">
              删除
            </el-button>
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

    <el-dialog v-model="dialogVisible" title="新增敏感词" width="420px" @closed="resetForm">
      <el-form ref="formRef" :model="form" :rules="rules" label-width="80px">
        <el-form-item label="敏感词" prop="word">
          <el-input v-model="form.word" placeholder="例如：代购、加微信" maxlength="30" show-word-limit />
        </el-form-item>
      </el-form>

      <template #footer>
        <el-button @click="dialogVisible = false">取消</el-button>
        <el-button type="primary" :loading="submitting" @click="handleSubmit">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { ElMessage } from 'element-plus/es/components/message/index'
import { ElMessageBox } from 'element-plus/es/components/message-box/index'
import type { FormInstance, FormRules } from 'element-plus'
import { Plus, Refresh, Search } from '@element-plus/icons-vue'
import {
  createSensitiveWord,
  deleteSensitiveWord,
  fetchSensitiveWords,
  updateSensitiveWord,
  type SensitiveWordItem
} from '@/api/sensitiveWord'
import { formatTime } from '@/utils/format'

const loading = ref(false)
const submitting = ref(false)
const dialogVisible = ref(false)
const list = ref<SensitiveWordItem[]>([])
const total = ref(0)

const query = reactive({ page: 1, per_page: 10, keyword: '' })
const formRef = ref<FormInstance>()
const form = reactive({ word: '' })

const rules: FormRules = {
  word: [
    { required: true, message: '请输入敏感词', trigger: 'blur' },
    { max: 30, message: '敏感词最多 30 个字', trigger: 'blur' }
  ]
}

async function loadList() {
  loading.value = true
  try {
    const result = await fetchSensitiveWords({
      page: query.page,
      per_page: query.per_page,
      keyword: query.keyword || undefined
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

function handleReset() {
  query.keyword = ''
  handleSearch()
}

function resetForm() {
  formRef.value?.resetFields()
  form.word = ''
}

function openCreate() {
  dialogVisible.value = true
}

async function handleSubmit() {
  if (!formRef.value) return

  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    await createSensitiveWord(form.word.trim())
    ElMessage.success('敏感词已添加，立即生效')
    dialogVisible.value = false
    loadList()
  } finally {
    submitting.value = false
  }
}

async function toggleEnabled(row: SensitiveWordItem) {
  const enabled = !row.enabled
  const updated = await updateSensitiveWord(row.id, { enabled })
  Object.assign(row, updated)
  ElMessage.success(enabled ? '已启用' : '已停用')
}

async function handleDelete(row: SensitiveWordItem) {
  const confirmed = await ElMessageBox.confirm(
    `确定删除敏感词「${row.word}」吗？`,
    '删除敏感词',
    { type: 'warning', confirmButtonText: '删除', cancelButtonText: '取消' }
  ).catch(() => false)
  if (!confirmed) return

  await deleteSensitiveWord(row.id)
  ElMessage.success('删除成功')
  loadList()
}

onMounted(loadList)
</script>
