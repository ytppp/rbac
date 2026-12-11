<template>
  <div class="page-container">
    <div class="page-card">
      <div class="table-toolbar">
        <el-input
          v-model="query.keyword"
          placeholder="搜索邮箱 / 昵称"
          clearable
          style="width: 220px"
          @keyup.enter="handleSearch"
        />
        <el-select v-model="query.status" placeholder="账号状态" clearable style="width: 130px">
          <el-option label="启用" :value="1" />
          <el-option label="禁用" :value="0" />
        </el-select>
        <el-select v-model="query.role_id" placeholder="所属角色" clearable style="width: 170px">
          <el-option v-for="role in roleOptions" :key="role.id" :label="role.name" :value="role.id" />
        </el-select>
        <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
        <el-button :icon="Refresh" @click="handleReset">重置</el-button>

        <div class="spacer" />

        <el-button v-perm="'system:user:list'" :icon="Download" :loading="exporting" @click="handleExport">
          导出 CSV
        </el-button>
        <el-button v-perm="'system:user:create'" type="primary" :icon="Plus" @click="openCreate">
          新增用户
        </el-button>
      </div>

      <el-table v-loading="loading" :data="list" border stripe>
        <el-table-column prop="id" label="ID" width="70" />
        <el-table-column label="头像" width="80">
          <template #default="{ row }">
            <!-- 有头像显示头像，没有则维持后台一贯的通用图标 -->
            <el-avatar v-if="row.avatar_url" :src="row.avatar_url" :size="32" />
            <el-avatar v-else :size="32" class="avatar-empty">
              <el-icon><UserFilled /></el-icon>
            </el-avatar>
          </template>
        </el-table-column>
        <el-table-column prop="name" label="昵称" min-width="120" />
        <el-table-column prop="email" label="邮箱" min-width="200" />
        <el-table-column label="角色" min-width="180">
          <template #default="{ row }">
            <el-tag v-for="role in row.roles" :key="role.id" size="small" class="tag-gap">
              {{ role.name }}
            </el-tag>
            <span v-if="!row.roles || row.roles.length === 0">-</span>
          </template>
        </el-table-column>
        <el-table-column label="状态" width="170">
          <template #default="{ row }">
            <el-switch
              :model-value="row.status === 1"
              :disabled="row.id === userStore.userInfo?.id || !canManage(row)"
              :before-change="() => toggleStatus(row)"
            />
            <div v-if="row.status === 0" class="muted">
              {{ row.banned_until ? `封禁至 ${formatTime(row.banned_until)}` : '已禁用' }}
            </div>
            <el-tag v-if="row.muted" size="small" type="warning" class="mute-tag">
              禁言至 {{ formatTime(row.muted_until) }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column v-if="isWide" label="最近登录" width="170">
          <template #default="{ row }">{{ formatTime(row.last_login_at) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="200" fixed="right">
          <template #default="{ row }">
            <el-tooltip :content="PROTECTED_TIP" :disabled="canManage(row)">
              <span class="action-group">
                <el-button link type="primary" @click="openProfile(row)">详情</el-button>
                <el-button
                  v-perm="'system:user:update'"
                  link
                  type="primary"
                  :disabled="!canManage(row)"
                  @click="openEdit(row)"
                >
                  编辑
                </el-button>
                <el-dropdown trigger="click" @command="handleRowCommand(row, String($event))">
                  <el-button link type="primary" class="more-trigger">
                    更多<el-icon class="more-arrow"><ArrowDown /></el-icon>
                  </el-button>
                  <template #dropdown>
                    <el-dropdown-menu>
                      <el-dropdown-item
                        v-perm="'system:user:update'"
                        command="ban"
                        :disabled="!canManage(row) || row.id === userStore.userInfo?.id"
                      >
                        {{ row.status === 0 ? '重新封禁' : '封禁' }}
                      </el-dropdown-item>
                      <el-dropdown-item
                        v-if="row.status === 0"
                        v-perm="'system:user:update'"
                        command="unban"
                        :disabled="!canManage(row) || row.id === userStore.userInfo?.id"
                      >
                        解封
                      </el-dropdown-item>
                      <el-dropdown-item
                        v-perm="'system:user:update'"
                        command="mute"
                        :disabled="!canManage(row) || row.id === userStore.userInfo?.id"
                      >
                        {{ row.muted ? '解除禁言' : '禁言' }}
                      </el-dropdown-item>
                      <el-dropdown-item
                        v-perm="'system:user:update'"
                        command="reset"
                        :disabled="!canManage(row)"
                      >
                        重置密码
                      </el-dropdown-item>
                      <el-dropdown-item
                        v-perm="'system:user:update'"
                        command="reset_passkeys"
                        :disabled="!canManage(row)"
                      >
                        重置两步验证
                      </el-dropdown-item>
                      <el-dropdown-item
                        v-perm="'system:user:delete'"
                        command="delete"
                        :disabled="!canManage(row)"
                        divided
                      >
                        删除
                      </el-dropdown-item>
                    </el-dropdown-menu>
                  </template>
                </el-dropdown>
              </span>
            </el-tooltip>
          </template>
        </el-table-column>

        <template #empty>
          <PageEmpty
            :title="hasActiveFilter ? '没有符合条件的用户' : '还没有用户'"
            :description="hasActiveFilter ? '换个关键词或筛选条件试试' : '新增用户后，这里会显示账号与登录状态'"
          >
            <template #actions>
              <el-button :icon="Refresh" @click="loadList">重新加载</el-button>
              <el-button v-perm="'system:user:create'" type="primary" :icon="Plus" @click="openCreate">
                新增用户
              </el-button>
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

    <!-- 新增 / 编辑 -->
    <FormDrawer
      v-model="dialogVisible"
      :title="isCreate ? '新增用户' : '编辑用户'"
      size="md"
      submit-text="确定"
      :loading="submitting"
      :dirty="userFormDirty"
      @submit="handleSubmit"
      @closed="resetForm"
    >
      <el-form ref="formRef" :model="form" :rules="rules" label-width="90px">
        <el-form-item label="邮箱" prop="email">
          <el-input v-model="form.email" placeholder="请输入邮箱" />
        </el-form-item>
        <el-form-item label="昵称" prop="name">
          <el-input v-model="form.name" placeholder="请输入昵称" />
        </el-form-item>
        <el-form-item v-if="isCreate" label="密码" prop="password">
          <el-input v-model="form.password" type="password" placeholder="至少 8 位，包含字母和数字" show-password />
        </el-form-item>
        <el-form-item label="角色" prop="role_ids">
          <el-select v-model="form.role_ids" multiple placeholder="请选择角色" style="width: 100%">
            <el-option v-for="role in roleOptions" :key="role.id" :label="role.name" :value="role.id" />
          </el-select>
        </el-form-item>
        <el-form-item label="状态">
          <el-radio-group v-model="form.status">
            <el-radio :value="1">启用</el-radio>
            <el-radio :value="0">禁用</el-radio>
          </el-radio-group>
        </el-form-item>
      </el-form>
    </FormDrawer>

    <!-- 重置密码 -->
    <FormDrawer
      v-model="resetVisible"
      title="重置密码"
      size="sm"
      submit-text="确定"
      :loading="submitting"
      :dirty="resetPasswordDirty"
      @submit="handleResetPassword"
      @closed="resetPasswordForm"
    >
      <el-form ref="resetFormRef" :model="resetPasswordData" :rules="resetRules" label-width="90px">
        <el-form-item label="新密码" prop="password">
          <el-input v-model="resetPasswordData.password" type="password" placeholder="至少 8 位，包含字母和数字" show-password />
        </el-form-item>
        <el-form-item label="确认密码" prop="password_confirmation">
          <el-input
            v-model="resetPasswordData.password_confirmation"
            type="password"
            placeholder="请再次输入新密码"
            show-password
          />
        </el-form-item>
      </el-form>
    </FormDrawer>

    <!-- 封禁 -->
    <FormDrawer
      v-model="banDialog.visible"
      title="封禁用户"
      size="sm"
      submit-text="确认封禁"
      submit-type="danger"
      :loading="banDialog.submitting"
      :dirty="Boolean(banDialog.reason.trim())"
      @submit="submitBan"
    >
      <p class="dialog-tip">
        封禁「<b>{{ banDialog.name }}</b>」后账号将立即无法登录，到期后自动解禁。
      </p>
      <el-form label-width="90px">
        <el-form-item label="封禁原因" required>
          <el-input
            v-model="banDialog.reason"
            type="textarea"
            :rows="3"
            maxlength="200"
            show-word-limit
            placeholder="请填写封禁原因，用户会在站内信中看到"
          />
        </el-form-item>
        <el-form-item label="封禁时长">
          <el-select v-model="banDialog.duration" style="width: 180px">
            <el-option label="1 天" :value="1" />
            <el-option label="3 天" :value="3" />
            <el-option label="7 天" :value="7" />
            <el-option label="30 天" :value="30" />
            <el-option label="永久" :value="0" />
          </el-select>
        </el-form-item>
      </el-form>
    </FormDrawer>

    <!-- 禁言 -->
    <FormDrawer
      v-model="muteDialog.visible"
      title="禁言用户"
      size="sm"
      submit-text="确认禁言"
      submit-type="warning"
      :loading="muteDialog.submitting"
      :dirty="Boolean(muteDialog.reason.trim())"
      @submit="submitMute"
    >
      <p class="dialog-tip">
        禁言「<b>{{ muteDialog.name }}</b>」期间只能浏览，不能发表评论或回复。
      </p>
      <el-form label-width="90px">
        <el-form-item label="禁言原因" required>
          <el-input
            v-model="muteDialog.reason"
            type="textarea"
            :rows="3"
            maxlength="200"
            show-word-limit
            placeholder="请填写禁言原因，用户会在站内信中看到"
          />
        </el-form-item>
        <el-form-item label="禁言时长">
          <el-select v-model="muteDialog.duration" style="width: 180px">
            <el-option label="1 天" :value="1" />
            <el-option label="3 天" :value="3" />
            <el-option label="7 天" :value="7" />
            <el-option label="30 天" :value="30" />
          </el-select>
        </el-form-item>
      </el-form>
    </FormDrawer>

    <!-- 用户详情 -->
    <el-drawer v-model="profile.visible" :title="profileTitle" size="760px">
      <div v-loading="profile.loading">
        <template v-if="profile.data">
          <el-descriptions :column="2" border>
            <el-descriptions-item label="昵称">{{ profile.data.user.name }}</el-descriptions-item>
            <el-descriptions-item label="邮箱">{{ profile.data.user.email }}</el-descriptions-item>
            <el-descriptions-item label="状态">
              {{ profile.data.user.status === 1 ? '启用' : '禁用' }}
            </el-descriptions-item>
            <el-descriptions-item label="角色">
              {{ (profile.data.user.roles || []).map((role) => role.name).join('、') || '—' }}
            </el-descriptions-item>
            <el-descriptions-item label="最近登录">
              {{ formatTime(profile.data.user.last_login_at) }}
            </el-descriptions-item>
            <el-descriptions-item label="注册时间">
              {{ formatTime(profile.data.user.created_at) }}
            </el-descriptions-item>
            <el-descriptions-item v-if="profile.data.user.banned_until || profile.data.user.ban_reason" label="封禁">
              {{ profile.data.user.ban_reason || '—' }}
              <span v-if="profile.data.user.banned_until">（至 {{ formatTime(profile.data.user.banned_until) }}）</span>
              <span v-else>（永久）</span>
            </el-descriptions-item>
            <el-descriptions-item v-if="profile.data.user.muted" label="禁言">
              {{ profile.data.user.mute_reason || '—' }}
              （至 {{ formatTime(profile.data.user.muted_until) }}）
            </el-descriptions-item>
          </el-descriptions>

          <div class="profile-stats">
            <div class="profile-stat">
              <span>发布内容</span>
              <b>{{ profile.data.stats.notes_count }}</b>
            </div>
            <div class="profile-stat">
              <span>评论</span>
              <b>{{ profile.data.stats.comments_count }}</b>
            </div>
            <div class="profile-stat profile-stat--danger">
              <span>被举报</span>
              <b>{{ profile.data.stats.reports_count }}</b>
            </div>
            <div class="profile-stat profile-stat--warning">
              <span>异常登录</span>
              <b>{{ profile.data.stats.abnormal_login_count }}</b>
            </div>
          </div>

          <el-tabs v-model="profile.tab">
            <el-tab-pane label="发布内容" name="notes">
              <el-table :data="profile.data.notes" size="small" border>
                <el-table-column prop="title" label="标题" min-width="180" show-overflow-tooltip />
                <el-table-column prop="channel" label="频道" width="90" />
                <el-table-column prop="status" label="状态" width="90" />
                <el-table-column prop="likes_count" label="点赞" width="70" />
                <el-table-column label="发布时间" width="150">
                  <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
                </el-table-column>
              </el-table>
              <el-empty v-if="!profile.data.notes.length" description="暂无发布内容" :image-size="60" />
            </el-tab-pane>

            <el-tab-pane label="评论" name="comments">
              <el-table :data="profile.data.comments" size="small" border>
                <el-table-column prop="content" label="评论内容" min-width="200" show-overflow-tooltip />
                <el-table-column prop="note_title" label="所属内容" min-width="140" show-overflow-tooltip />
                <el-table-column prop="likes_count" label="点赞" width="70" />
                <el-table-column label="时间" width="150">
                  <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
                </el-table-column>
              </el-table>
              <el-empty v-if="!profile.data.comments.length" description="暂无评论" :image-size="60" />
            </el-tab-pane>

            <el-tab-pane label="被举报" name="reports">
              <el-table :data="profile.data.reports" size="small" border>
                <el-table-column label="对象" width="90">
                  <template #default="{ row }">{{ row.target_type === 'comment' ? '评论' : '内容' }}</template>
                </el-table-column>
                <el-table-column prop="target_title" label="内容摘要" min-width="160" show-overflow-tooltip />
                <el-table-column prop="reason" label="原因" width="90" />
                <el-table-column prop="status" label="状态" width="90" />
                <el-table-column label="举报人" width="110">
                  <template #default="{ row }">{{ row.reporter?.name || '—' }}</template>
                </el-table-column>
                <el-table-column label="时间" width="150">
                  <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
                </el-table-column>
              </el-table>
              <el-empty v-if="!profile.data.reports.length" description="没有被举报记录" :image-size="60" />
            </el-tab-pane>

            <el-tab-pane label="登录记录" name="logs">
              <el-table :data="profile.data.login_logs" size="small" border>
                <el-table-column label="结果" width="80">
                  <template #default="{ row }">
                    <el-tag :type="row.success ? 'success' : 'danger'" size="small">
                      {{ row.success ? '成功' : '失败' }}
                    </el-tag>
                  </template>
                </el-table-column>
                <el-table-column prop="ip" label="IP" width="130" />
                <el-table-column label="异常" min-width="180">
                  <template #default="{ row }">
                    <span v-if="row.abnormal" class="abnormal-text">{{ row.abnormal_reason }}</span>
                    <span v-else class="muted">—</span>
                  </template>
                </el-table-column>
                <el-table-column label="时间" width="150">
                  <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
                </el-table-column>
              </el-table>
              <el-empty v-if="!profile.data.login_logs.length" description="暂无登录记录" :image-size="60" />
            </el-tab-pane>
          </el-tabs>
        </template>
      </div>
    </el-drawer>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus/es/components/message/index'
import { ElMessageBox } from 'element-plus/es/components/message-box/index'
import type { FormInstance, FormRules } from 'element-plus'
import { ArrowDown, Plus, Download, Refresh, Search, UserFilled } from '@element-plus/icons-vue'
import {
  banUser,
  createUser,
  deleteUser,
  fetchUserProfile,
  fetchUsers,
  muteUser,
  resetUserPasskeys,
  resetUserPassword,
  unbanUser,
  unmuteUser,
  updateUser,
  updateUserStatus,
  type UserProfileResult
} from '@/api/user'
import { exportUsersCsv } from '@/api/export'
import { fetchRoleOptions } from '@/api/role'
import FormDrawer from '@/components/FormDrawer.vue'
import PageEmpty from '@/components/PageEmpty.vue'
import { SUPER_ADMIN_ROLE, useUserStore } from '@/stores/user'
import { formatTime } from '@/utils/format'
import { matchesRouteQuery, queryNumber, queryString, toRouteQuery } from '@/utils/query'
import { useWideScreen } from '@/utils/responsive'
import type { RoleOption, UserInfo } from '@/types'

const userStore = useUserStore()

const PROTECTED_TIP = '超级管理员账号仅超级管理员可操作'

const loading = ref(false)
const exporting = ref(false)
const submitting = ref(false)
const dialogVisible = ref(false)
const isCreate = ref(true)
const list = ref<UserInfo[]>([])
const total = ref(0)
const roleOptions = ref<RoleOption[]>([])

const query = reactive({
  page: 1,
  per_page: 10,
  keyword: '',
  status: undefined as number | undefined,
  role_id: undefined as number | undefined
})

const formRef = ref<FormInstance>()
const form = reactive({
  id: 0,
  email: '',
  name: '',
  password: '',
  status: 1,
  role_ids: [] as number[]
})

const rules: FormRules = {
  email: [
    { required: true, message: '请输入邮箱', trigger: 'blur' },
    { type: 'email', message: '邮箱格式不正确', trigger: 'blur' }
  ],
  name: [{ required: true, message: '请输入昵称', trigger: 'blur' }],
  password: [
    { required: true, message: '请输入密码', trigger: 'blur' },
    { min: 8, message: '密码至少 8 位', trigger: 'blur' },
    { pattern: /^(?=.*[A-Za-z])(?=.*\d).+$/, message: '密码需同时包含字母和数字', trigger: 'blur' }
  ],
  role_ids: [{ required: true, message: '请至少选择一个角色', trigger: 'change' }]
}

const resetFormRef = ref<FormInstance>()
const resetVisible = ref(false)
const resetTargetId = ref(0)
const resetPasswordData = reactive({ password: '', password_confirmation: '' })

// 封禁 / 禁言弹框：duration 为 0 表示永久封禁
const banDialog = reactive({
  visible: false,
  id: 0,
  name: '',
  reason: '',
  duration: 7,
  submitting: false
})
const muteDialog = reactive({
  visible: false,
  id: 0,
  name: '',
  reason: '',
  duration: 7,
  submitting: false
})

const route = useRoute()
const router = useRouter()
// 窄屏隐藏「最近登录」列，优先保留账号、角色与操作列
const { isWide } = useWideScreen()

/** 当前是否有筛选条件，用于空态文案 */
const hasActiveFilter = computed(
  () => Boolean(query.keyword || query.status !== undefined || query.role_id !== undefined)
)

/** 新增 / 编辑表单基线，用于判断是否有未保存修改 */
const formBaseline = ref('')

function userFormSnapshot() {
  return JSON.stringify({
    email: form.email,
    name: form.name,
    password: form.password,
    status: form.status,
    role_ids: form.role_ids
  })
}

const userFormDirty = computed(() => dialogVisible.value && userFormSnapshot() !== formBaseline.value)
const resetPasswordDirty = computed(
  () => Boolean(resetPasswordData.password || resetPasswordData.password_confirmation)
)

/** 把当前筛选整理成地址栏参数 */
function buildRouteQuery() {
  return toRouteQuery(
    {
      keyword: query.keyword,
      status: query.status,
      role_id: query.role_id,
      page: query.page,
      per_page: query.per_page
    },
    { page: 1, per_page: 10 }
  )
}

function syncRouteQuery() {
  const next = buildRouteQuery()
  if (!matchesRouteQuery(route.query, next)) {
    router.replace({ query: next })
  }
}

/** 从地址栏还原筛选；status 只接受 0 / 1 */
function restoreFromRoute() {
  query.keyword = queryString(route.query, 'keyword') ?? ''
  const status = queryNumber(route.query, 'status')
  query.status = status === 0 || status === 1 ? status : undefined
  query.role_id = queryNumber(route.query, 'role_id')
  query.page = queryNumber(route.query, 'page') ?? 1
  query.per_page = queryNumber(route.query, 'per_page') ?? 10
}

// 用户详情抽屉
const profile = reactive<{
  visible: boolean
  loading: boolean
  tab: string
  data: UserProfileResult | null
}>({
  visible: false,
  loading: false,
  tab: 'notes',
  data: null
})
const profileTitle = computed(() => `用户详情 · ${profile.data?.user.name ?? ''}`)
const resetRules: FormRules = {
  password: [
    { required: true, message: '请输入新密码', trigger: 'blur' },
    { min: 8, message: '密码至少 8 位', trigger: 'blur' },
    { pattern: /^(?=.*[A-Za-z])(?=.*\d).+$/, message: '密码需同时包含字母和数字', trigger: 'blur' }
  ],
  password_confirmation: [
    {
      validator: (_rule, value, callback) => {
        if (!value) return callback(new Error('请再次输入新密码'))
        if (value !== resetPasswordData.password) return callback(new Error('两次输入的密码不一致'))
        return callback()
      },
      trigger: 'blur'
    }
  ]
}

/** 该行是否为超级管理员账号 */
function isSuperAdminRow(row: UserInfo) {
  return (row.roles || []).some((role) => role.code === SUPER_ADMIN_ROLE)
}

/** 当前登录人能否操作该行：超管账号只有超管能动 */
function canManage(row: UserInfo) {
  return userStore.isSuperAdmin || !isSuperAdminRow(row)
}

/** 操作列「更多」下拉：按命令分发到原有处理函数 */
function handleRowCommand(row: UserInfo, command: string) {
  if (command === 'ban') {
    openBan(row)
    return
  }
  if (command === 'unban') {
    handleUnban(row)
    return
  }
  if (command === 'mute') {
    if (row.muted) {
      handleUnmute(row)
    } else {
      openMute(row)
    }
    return
  }
  if (command === 'reset') {
    openReset(row)
    return
  }
  if (command === 'reset_passkeys') {
    handleResetPasskeys(row)
    return
  }
  if (command === 'delete') {
    handleDelete(row)
  }
}

async function loadList() {
  loading.value = true
  try {
    const result = await fetchUsers({
      page: query.page,
      per_page: query.per_page,
      keyword: query.keyword || undefined,
      status: query.status,
      role_id: query.role_id
    })
    list.value = result.items
    total.value = result.meta.total
    syncRouteQuery()
  } finally {
    loading.value = false
  }
}

async function loadRoleOptions() {
  const result = await fetchRoleOptions()
  roleOptions.value = result.items
}

function handleSearch() {
  query.page = 1
  loadList()
}

/** 按当前筛选条件导出用户 CSV */
async function handleExport() {
  exporting.value = true
  try {
    await exportUsersCsv({
      keyword: query.keyword || undefined,
      status: query.status,
      role_id: query.role_id
    })
    ElMessage.success('导出已开始')
  } finally {
    exporting.value = false
  }
}

function handleReset() {
  query.keyword = ''
  query.status = undefined
  query.role_id = undefined
  handleSearch()
}

function resetForm() {
  formRef.value?.resetFields()
  form.id = 0
  form.email = ''
  form.name = ''
  form.password = ''
  form.status = 1
  form.role_ids = []
}

function openCreate() {
  isCreate.value = true
  dialogVisible.value = true
  // 记录基线，空白表单视为未修改
  formBaseline.value = userFormSnapshot()
}

function openEdit(row: UserInfo) {
  isCreate.value = false
  dialogVisible.value = true
  form.id = row.id
  form.email = row.email
  form.name = row.name
  form.status = row.status
  form.role_ids = row.role_ids ? [...row.role_ids] : []
  formBaseline.value = userFormSnapshot()
}

async function handleSubmit() {
  if (!formRef.value) return
  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    if (isCreate.value) {
      await createUser({
        email: form.email,
        name: form.name,
        password: form.password,
        status: form.status,
        role_ids: form.role_ids
      })
      ElMessage.success('新增成功')
    } else {
      await updateUser(form.id, {
        email: form.email,
        name: form.name,
        status: form.status,
        role_ids: form.role_ids
      })
      ElMessage.success('保存成功')
    }
    dialogVisible.value = false
    loadList()
  } catch {
    // 错误提示已统一处理
  } finally {
    submitting.value = false
  }
}

async function toggleStatus(row: UserInfo) {
  const nextStatus = row.status === 1 ? 0 : 1
  try {
    await updateUserStatus(row.id, nextStatus)
    ElMessage.success(nextStatus === 1 ? '已启用' : '已禁用')
    await loadList()
    return true
  } catch {
    return false
  }
}

function openReset(row: UserInfo) {
  resetTargetId.value = row.id
  resetVisible.value = true
}

/** 重置两步验证：设备丢失兜底，重置后该用户已绑定的 Passkey 全部解绑 */
async function handleResetPasskeys(row: UserInfo) {
  try {
    await ElMessageBox.confirm(
      `确定重置「${row.name}」的两步验证吗？该用户已绑定的全部 Passkey 会被解绑，下次登录只需邮箱和密码。`,
      '重置两步验证',
      { type: 'warning', confirmButtonText: '确定重置', cancelButtonText: '取消' }
    )
  } catch {
    // 用户取消
    return
  }

  try {
    await resetUserPasskeys(row.id)
    ElMessage.success('已重置该用户的两步验证')
    loadList()
  } catch {
    // 错误提示已统一处理
  }
}

async function openProfile(row: UserInfo) {
  profile.visible = true
  profile.loading = true
  profile.tab = 'notes'
  profile.data = null
  try {
    profile.data = await fetchUserProfile(row.id)
  } catch {
    profile.visible = false
  } finally {
    profile.loading = false
  }
}

function openBan(row: UserInfo) {
  banDialog.id = row.id
  banDialog.name = row.name
  banDialog.reason = ''
  banDialog.duration = 7
  banDialog.visible = true
}

async function submitBan() {
  const reason = banDialog.reason.trim()
  if (!reason) {
    ElMessage.warning('请填写封禁原因')
    return
  }

  banDialog.submitting = true
  try {
    const permanent = banDialog.duration === 0
    await banUser(banDialog.id, {
      reason,
      permanent,
      duration_days: permanent ? null : banDialog.duration
    })
    ElMessage.success(permanent ? '已永久封禁' : '已封禁，到期自动解禁')
    banDialog.visible = false
    await loadList()
  } finally {
    banDialog.submitting = false
  }
}

async function handleUnban(row: UserInfo) {
  try {
    await ElMessageBox.confirm(`确定解封用户「${row.name}」吗？解封后账号可立即登录。`, '解封', {
      type: 'warning'
    })
  } catch {
    return
  }
  await unbanUser(row.id)
  ElMessage.success('已解封')
  loadList()
}

function openMute(row: UserInfo) {
  muteDialog.id = row.id
  muteDialog.name = row.name
  muteDialog.reason = ''
  muteDialog.duration = 7
  muteDialog.visible = true
}

async function submitMute() {
  const reason = muteDialog.reason.trim()
  if (!reason) {
    ElMessage.warning('请填写禁言原因')
    return
  }

  muteDialog.submitting = true
  try {
    await muteUser(muteDialog.id, { reason, duration_days: muteDialog.duration })
    ElMessage.success('已禁言，到期自动解除')
    muteDialog.visible = false
    await loadList()
  } finally {
    muteDialog.submitting = false
  }
}

async function handleUnmute(row: UserInfo) {
  try {
    await ElMessageBox.confirm(`确定解除用户「${row.name}」的禁言吗？`, '解除禁言', { type: 'warning' })
  } catch {
    return
  }
  await unmuteUser(row.id)
  ElMessage.success('已解除禁言')
  loadList()
}

function resetPasswordForm() {
  resetFormRef.value?.resetFields()
  resetPasswordData.password = ''
  resetPasswordData.password_confirmation = ''
}

async function handleResetPassword() {
  if (!resetFormRef.value) return
  const valid = await resetFormRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    await resetUserPassword(resetTargetId.value, {
      password: resetPasswordData.password,
      password_confirmation: resetPasswordData.password_confirmation
    })
    ElMessage.success('密码已重置')
    resetVisible.value = false
  } catch {
    // 错误提示已统一处理
  } finally {
    submitting.value = false
  }
}

async function handleDelete(row: UserInfo) {
  try {
    await ElMessageBox.confirm(`确定删除用户「${row.name}」吗？`, '提示', { type: 'warning' })
  } catch {
    return
  }
  await deleteUser(row.id)
  ElMessage.success('删除成功')
  loadList()
}

onMounted(() => {
  // 先按地址栏还原筛选，再加载
  restoreFromRoute()
  loadRoleOptions()
  loadList()
})

// 全局搜索跳转或浏览器前进后退时，按新的地址栏参数重新加载
watch(
  () => route.query,
  () => {
    if (route.path !== '/system/user') return
    if (matchesRouteQuery(route.query, buildRouteQuery())) return
    restoreFromRoute()
    loadList()
  }
)
</script>

<style scoped>
.tag-gap {
  margin-right: 6px;
}

.action-group {
  display: inline-block;
}

/* 操作列「更多」：和前面的文字按钮保持同样的间距 */
.more-trigger {
  margin-left: 12px;
}

.more-arrow {
  margin-left: 2px;
  font-size: 12px;
}

.avatar-empty {
  background: #c0c4cc;
}

.muted {
  margin-top: 4px;
  color: var(--el-text-color-secondary);
  font-size: 12px;
}

.mute-tag {
  margin-top: 4px;
}

.dialog-tip {
  margin-bottom: 14px;
  color: var(--el-text-color-secondary);
  font-size: 13px;
}

.dialog-tip b {
  color: var(--el-text-color-primary);
}

.profile-stats {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  margin: 16px 0;
}

.profile-stat {
  display: flex;
  align-items: baseline;
  gap: 8px;
  padding: 8px 14px;
  border-radius: 10px;
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
  font-size: 13px;
}

.profile-stat b {
  font-size: 18px;
}

.profile-stat--danger {
  background: var(--el-color-danger-light-9);
  color: var(--el-color-danger);
}

.profile-stat--warning {
  background: var(--el-color-warning-light-9);
  color: var(--el-color-warning);
}

.abnormal-text {
  color: var(--el-color-danger);
  font-size: 12px;
}
</style>
