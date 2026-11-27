<template>
  <div class="page-container">
    <div class="page-card">
      <div class="table-toolbar">
        <div class="hint">
          频道用于 app 首页导航；改名会同步历史内容，下线后该频道内容将从 app 隐藏。
        </div>
        <div class="spacer" />
        <el-button :icon="Refresh" @click="loadList">刷新</el-button>
        <el-button v-perm="'content:channel:create'" type="primary" :icon="Plus" @click="openCreate">
          新增频道
        </el-button>
      </div>

      <el-table v-loading="loading" :data="list" border stripe>
        <el-table-column prop="id" label="ID" width="70" />
        <el-table-column label="图标" width="80" align="center">
          <template #default="{ row }">
            <span class="channel-icon">{{ row.icon || '—' }}</span>
          </template>
        </el-table-column>
        <el-table-column prop="name" label="频道名" min-width="160" />
        <el-table-column prop="sort" label="排序" width="90" />
        <el-table-column prop="notes_count" label="内容数" width="100" />
        <el-table-column label="状态" width="100">
          <template #default="{ row }">
            <el-tag size="small" :type="row.status === 'enabled' ? 'success' : 'info'">
              {{ row.status === 'enabled' ? '已上线' : '已下线' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="180" fixed="right">
          <template #default="{ row }">
            <el-button v-perm="'content:channel:update'" link type="primary" @click="openEdit(row)">
              编辑
            </el-button>
            <el-button
              v-perm="'content:channel:update'"
              link
              :type="row.status === 'enabled' ? 'danger' : 'success'"
              @click="toggleStatus(row)"
            >
              {{ row.status === 'enabled' ? '下线' : '上线' }}
            </el-button>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <el-dialog
      v-model="dialogVisible"
      :title="isCreate ? '新增频道' : '编辑频道'"
      width="480px"
      @closed="resetForm"
    >
      <el-form ref="formRef" :model="form" :rules="rules" label-width="80px">
        <el-form-item label="频道名" prop="name">
          <el-input v-model="form.name" placeholder="例如：穿搭、美食、旅行" maxlength="30" show-word-limit />
        </el-form-item>
        <el-form-item label="图标">
          <ChannelIconPicker v-model="form.icon" />
          <span class="hint block">从图标库选择，app 频道导航会显示该图标</span>
        </el-form-item>
        <el-form-item label="排序">
          <el-input-number v-model="form.sort" :min="0" />
          <span class="hint block">数字越小越靠前</span>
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
import { Plus, Refresh } from '@element-plus/icons-vue'
import ChannelIconPicker from '@/components/ChannelIconPicker.vue'
import {
  createChannel,
  fetchChannels,
  updateChannel,
  updateChannelStatus,
  type AdminChannel
} from '@/api/channel'

const loading = ref(false)
const submitting = ref(false)
const dialogVisible = ref(false)
const isCreate = ref(true)
const list = ref<AdminChannel[]>([])

const formRef = ref<FormInstance>()
const form = reactive({
  id: 0,
  name: '',
  icon: '',
  sort: 0
})

const rules: FormRules = {
  name: [
    { required: true, message: '请输入频道名', trigger: 'blur' },
    { max: 30, message: '频道名最多 30 个字', trigger: 'blur' }
  ]
}

async function loadList() {
  loading.value = true
  try {
    const result = await fetchChannels()
    list.value = result.items
  } finally {
    loading.value = false
  }
}

function resetForm() {
  formRef.value?.resetFields()
  form.id = 0
  form.name = ''
  form.icon = ''
  form.sort = 0
}

function openCreate() {
  isCreate.value = true
  dialogVisible.value = true
}

function openEdit(row: AdminChannel) {
  isCreate.value = false
  form.id = row.id
  form.name = row.name
  form.icon = row.icon
  form.sort = row.sort
  dialogVisible.value = true
}

async function handleSubmit() {
  if (!formRef.value) return

  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    const payload = { name: form.name.trim(), icon: form.icon.trim(), sort: form.sort }
    if (isCreate.value) {
      await createChannel(payload)
      ElMessage.success('频道已创建')
    } else {
      await updateChannel(form.id, payload)
      ElMessage.success('频道已更新，历史内容已同步新名称')
    }
    dialogVisible.value = false
    loadList()
  } finally {
    submitting.value = false
  }
}

async function toggleStatus(row: AdminChannel) {
  if (row.status === 'enabled') {
    const confirmed = await ElMessageBox.confirm(
      `下线「${row.name}」后，该频道及其 ${row.notes_count} 条内容将从 app 隐藏，确定吗？`,
      '下线频道',
      { type: 'warning', confirmButtonText: '下线', cancelButtonText: '取消' }
    ).catch(() => false)
    if (!confirmed) return
  }

  const next = row.status === 'enabled' ? 'disabled' : 'enabled'
  const updated = await updateChannelStatus(row.id, next)
  Object.assign(row, updated)
  ElMessage.success(next === 'enabled' ? '频道已上线' : '频道已下线')
}

onMounted(loadList)
</script>

<style scoped>
.channel-icon {
  font-size: 20px;
  line-height: 1;
}
</style>
