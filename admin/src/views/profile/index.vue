<template>
  <div class="page-container">
    <el-card shadow="never">
      <template #header>
        <span>头像</span>
      </template>

      <div class="avatar-row">
        <el-avatar :size="72" :src="avatarUrl">{{ avatarText }}</el-avatar>
        <div class="avatar-actions">
          <el-upload
            :show-file-list="false"
            accept="image/png,image/jpeg,image/webp"
            :before-upload="handleUploadAvatar"
          >
            <el-button :loading="submitting">上传头像</el-button>
          </el-upload>
          <el-button v-if="avatarUrl" :disabled="submitting" @click="handleRemoveAvatar">删除头像</el-button>
          <p class="avatar-hint">支持 PNG / JPEG / WebP，大图会自动压缩到 512px 后上传</p>
        </div>
      </div>
    </el-card>

    <el-card shadow="never" class="section-card">
      <template #header>
        <span>基本资料</span>
      </template>

      <el-form ref="profileFormRef" :model="profileForm" :rules="profileRules" label-width="90px" class="narrow-form">
        <el-form-item label="邮箱" prop="email">
          <el-input v-model="profileForm.email" />
        </el-form-item>
        <el-form-item label="昵称" prop="name">
          <el-input v-model="profileForm.name" />
        </el-form-item>
        <el-form-item>
          <el-button type="primary" :loading="submitting" @click="handleUpdateProfile">保存</el-button>
        </el-form-item>
      </el-form>
    </el-card>

    <el-card shadow="never" class="section-card">
      <template #header>
        <span>修改密码</span>
      </template>

      <el-form
        ref="passwordFormRef"
        :model="passwordForm"
        :rules="passwordRules"
        label-width="90px"
        class="narrow-form"
      >
        <el-form-item label="当前密码" prop="current_password">
          <el-input v-model="passwordForm.current_password" type="password" show-password />
        </el-form-item>
        <el-form-item label="新密码" prop="password">
          <el-input v-model="passwordForm.password" type="password" show-password />
        </el-form-item>
        <el-form-item label="确认密码" prop="password_confirmation">
          <el-input v-model="passwordForm.password_confirmation" type="password" show-password />
        </el-form-item>
        <el-form-item>
          <el-button type="primary" :loading="submitting" @click="handleUpdatePassword">修改密码</el-button>
        </el-form-item>
      </el-form>
    </el-card>

    <el-card shadow="never" class="section-card">
      <template #header>
        <div class="card-header">
          <span>两步验证</span>
          <el-tag :type="otpEnabled ? 'success' : 'info'" size="small">
            {{ otpEnabled ? '已启用' : '未启用' }}
          </el-tag>
        </div>
      </template>

      <el-alert
        v-if="otpSetupRequired && !otpEnabled"
        type="warning"
        :closable="false"
        show-icon
        class="otp-alert"
        title="你的账号权限较高，必须开启两步验证或绑定 Passkey 后才能继续使用后台功能。"
      />
      <p class="otp-hint">
        开启后登录后台需额外输入验证器上的 6 位动态码。设备丢失时可用恢复码登录，
        也可让超级管理员在用户管理中重置。
      </p>
      <div class="otp-actions">
        <el-button v-if="!otpEnabled" type="primary" :loading="otpSetup.loading" @click="openOtpSetup">
          启用两步验证
        </el-button>
        <template v-else>
          <el-button :loading="recovery.loading" @click="openRecoveryCodes">重新生成恢复码</el-button>
          <el-button type="danger" plain :loading="otpDisable.loading" @click="openOtpDisable">
            关闭两步验证
          </el-button>
        </template>
      </div>
    </el-card>

    <el-card shadow="never" class="section-card">
      <template #header>
        <div class="card-header">
          <span>Passkey 免密登录</span>
          <el-tag :type="passkeys.length ? 'success' : 'info'" size="small">
            {{ passkeys.length ? `已绑定 ${passkeys.length} 个` : '未绑定' }}
          </el-tag>
        </div>
      </template>

      <p class="otp-hint">
        绑定后可在登录页用系统指纹 / 面容 / PIN 免密登录，无需输入密码与动态码；
        密码登录始终保留，解绑全部设备也不会锁死账号。
      </p>

      <el-table v-if="passkeys.length" :data="passkeys" border size="small">
        <el-table-column label="设备" min-width="140">
          <template #default="{ row }">{{ row.nickname || '未命名设备' }}</template>
        </el-table-column>
        <el-table-column label="最近使用" width="170">
          <template #default="{ row }">
            <span :class="{ muted: !row.last_used_at }">
              {{ row.last_used_at ? formatTime(row.last_used_at) : '未使用' }}
            </span>
          </template>
        </el-table-column>
        <el-table-column label="绑定时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="90" fixed="right">
          <template #default="{ row }">
            <el-button link type="danger" @click="handleDeletePasskey(row)">解绑</el-button>
          </template>
        </el-table-column>
      </el-table>

      <div class="otp-actions passkey-actions">
        <el-button
          type="primary"
          :loading="passkeyLoading"
          :disabled="passkeys.length >= passkeyMax"
          @click="handleAddPasskey"
        >
          绑定新设备
        </el-button>
        <span v-if="passkeys.length >= passkeyMax" class="muted">
          最多绑定 {{ passkeyMax }} 个，请先解绑不用的设备
        </span>
      </div>
    </el-card>

    <el-card shadow="never" class="section-card">
      <template #header>
        <div class="card-header">
          <span>登录设备</span>
          <el-tag type="info" size="small">在线 {{ sessions.length }} 台</el-tag>
        </div>
      </template>

      <p class="otp-hint">
        这里列出当前账号仍可使用的登录会话。发现陌生设备时可直接下线；
        修改密码或退出登录也会让对应设备立即失效。
      </p>

      <el-table v-if="sessions.length" :data="sessions" border size="small">
        <el-table-column label="设备" min-width="170">
          <template #default="{ row }">
            <span>{{ describeDevice(row.user_agent) }}</span>
            <el-tag v-if="row.current" size="small" type="success" class="current-tag">当前设备</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="IP" width="140">
          <template #default="{ row }">{{ row.ip || '—' }}</template>
        </el-table-column>
        <el-table-column label="最近活跃" width="170">
          <template #default="{ row }">{{ row.last_seen_at ? formatTime(row.last_seen_at) : '—' }}</template>
        </el-table-column>
        <el-table-column label="登录时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="90" fixed="right">
          <template #default="{ row }">
            <span v-if="row.current" class="muted">当前</span>
            <el-button v-else link type="danger" @click="handleRevokeSession(row)">下线</el-button>
          </template>
        </el-table-column>
      </el-table>

      <div class="otp-actions">
        <el-button :loading="sessionLoading" @click="loadSessions">刷新列表</el-button>
        <el-button type="danger" plain :disabled="sessions.length <= 1" @click="handleRevokeOtherSessions">
          下线其他设备
        </el-button>
      </div>
    </el-card>

    <el-card shadow="never" class="section-card">
      <template #header>
        <div class="card-header">
          <span>最近安全活动</span>
        </div>
      </template>

      <p class="otp-hint">
        登录、改密、换邮箱与强认证变更都会记录在这里，发现陌生操作请及时改密并下线设备。
      </p>

      <el-timeline v-if="securityEvents.length">
        <el-timeline-item
          v-for="item in securityEvents"
          :key="item.id"
          :timestamp="formatTime(item.created_at)"
          placement="top"
        >
          <div class="event-line">
            <el-tag size="small" type="info">{{ item.label }}</el-tag>
            <span>{{ item.detail || '—' }}</span>
            <span v-if="item.ip" class="muted">IP {{ item.ip }}</span>
          </div>
        </el-timeline-item>
      </el-timeline>
      <el-empty v-else description="暂无安全活动" :image-size="60" />
    </el-card>

    <el-card shadow="never" class="section-card">
      <template #header>
        <span>我的角色与权限</span>
      </template>

      <el-descriptions :column="1" border>
        <el-descriptions-item label="角色">
          <el-tag v-for="role in userStore.userInfo?.roles" :key="role.id" class="tag-gap">
            {{ role.name }}（{{ role.code }}）
          </el-tag>
          <span v-if="!userStore.userInfo?.roles?.length">未分配角色</span>
        </el-descriptions-item>
        <el-descriptions-item label="权限码">
          <el-tag v-for="code in userStore.permissions" :key="code" type="info" size="small" class="tag-gap">
            {{ code }}
          </el-tag>
        </el-descriptions-item>
      </el-descriptions>
    </el-card>

    <!-- 启用两步验证：扫码 -> 输入动态码 -> 展示恢复码 -->
    <el-dialog v-model="otpSetup.visible" title="启用两步验证" width="480px" :close-on-click-modal="false">
      <template v-if="otpSetup.step === 'scan'">
        <p class="otp-tip">用验证器 App（Google Authenticator、1Password 等）扫描二维码：</p>
        <div class="otp-qr">
          <img :src="otpQrDataUri" alt="两步验证二维码" />
        </div>
        <p class="otp-tip">无法扫码时，手动输入密钥：</p>
        <el-input :model-value="otpSetup.secret" readonly>
          <template #append>
            <el-button @click="copyText(otpSetup.secret)">复制</el-button>
          </template>
        </el-input>
        <p class="otp-tip">输入验证器上显示的 6 位动态码完成启用：</p>
        <el-input v-model="otpSetup.code" maxlength="6" placeholder="6 位动态码" class="otp-code-input" />
      </template>

      <template v-else>
        <el-alert type="warning" :closable="false" show-icon class="otp-alert">
          <template #title>恢复码只显示这一次，请立即保存到安全的地方。</template>
        </el-alert>
        <div class="recovery-codes">
          <span v-for="code in otpSetup.recoveryCodes" :key="code" class="recovery-code">{{ code }}</span>
        </div>
        <el-button link type="primary" @click="copyText(otpSetup.recoveryCodes.join('\n'))">
          复制全部恢复码
        </el-button>
      </template>

      <template #footer>
        <template v-if="otpSetup.step === 'scan'">
          <el-button @click="otpSetup.visible = false">取消</el-button>
          <el-button type="primary" :loading="otpSetup.loading" @click="handleConfirmOtp">确认启用</el-button>
        </template>
        <el-button v-else type="primary" @click="closeOtpSetup">我已保存</el-button>
      </template>
    </el-dialog>

    <!-- 关闭两步验证 -->
    <el-dialog v-model="otpDisable.visible" title="关闭两步验证" width="420px" :close-on-click-modal="false">
      <p class="otp-tip">为确认是本人操作，请输入当前密码与动态码（或恢复码）。</p>
      <el-input v-model="otpDisable.password" type="password" show-password placeholder="当前密码" class="otp-field" />
      <el-input v-model="otpDisable.code" placeholder="6 位动态码或恢复码" class="otp-field" />
      <template #footer>
        <el-button @click="otpDisable.visible = false">取消</el-button>
        <el-button type="danger" :loading="otpDisable.loading" @click="handleDisableOtp">确认关闭</el-button>
      </template>
    </el-dialog>

    <!-- 重新生成恢复码 -->
    <el-dialog v-model="recovery.visible" title="重新生成恢复码" width="480px" :close-on-click-modal="false">
      <template v-if="recovery.step === 'verify'">
        <p class="otp-tip">旧恢复码会全部作废，请输入当前密码与动态码（或恢复码）。</p>
        <el-input v-model="recovery.password" type="password" show-password placeholder="当前密码" class="otp-field" />
        <el-input v-model="recovery.code" placeholder="6 位动态码或恢复码" class="otp-field" />
      </template>

      <template v-else>
        <el-alert type="warning" :closable="false" show-icon class="otp-alert">
          <template #title>新恢复码只显示这一次，请立即保存到安全的地方。</template>
        </el-alert>
        <div class="recovery-codes">
          <span v-for="code in recovery.codes" :key="code" class="recovery-code">{{ code }}</span>
        </div>
        <el-button link type="primary" @click="copyText(recovery.codes.join('\n'))">复制全部恢复码</el-button>
      </template>

      <template #footer>
        <template v-if="recovery.step === 'verify'">
          <el-button @click="recovery.visible = false">取消</el-button>
          <el-button type="primary" :loading="recovery.loading" @click="handleRegenerateRecoveryCodes">
            确认生成
          </el-button>
        </template>
        <el-button v-else type="primary" @click="recovery.visible = false">我已保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import type { FormInstance, FormRules } from 'element-plus'
import { browserSupportsWebAuthn, startRegistration } from '@simplewebauthn/browser'
import {
  confirmOtp,
  disableOtp,
  regenerateRecoveryCodes,
  removeAvatar,
  setupOtp,
  updatePassword,
  updateProfile,
  uploadAvatar
} from '@/api/auth'
import {
  createPasskey,
  deletePasskey,
  fetchPasskeys,
  fetchRegistrationOptions,
  type PasskeyItem
} from '@/api/passkey'
import {
  fetchSessions,
  revokeOtherSessions,
  revokeSession,
  type LoginSession
} from '@/api/session'
import { fetchSecurityEvents, type SecurityEventItem } from '@/api/securityEvent'
import { compressImage } from '@/utils/image'
import { formatTime } from '@/utils/format'
import { usePermissionStore } from '@/stores/permission'
import { useUserStore } from '@/stores/user'

const router = useRouter()
const route = useRoute()
const userStore = useUserStore()
const permissionStore = usePermissionStore()

const submitting = ref(false)

// 有头像就显示图片，没有则回退为昵称首字
const avatarUrl = computed(() => userStore.userInfo?.avatar_url || undefined)
const avatarText = computed(() => (userStore.userInfo?.name || 'U').slice(0, 1))

async function handleUploadAvatar(file: File) {
  if (file.size > 10 * 1024 * 1024) {
    ElMessage.warning('头像原图不能超过 10MB')
    return false
  }

  submitting.value = true
  try {
    // 头像不需要原图，统一缩到 512px 以内再上传
    const compressed = await compressImage(file, {
      maxEdge: 512,
      quality: 0.9,
      minSize: 300 * 1024,
    })
    userStore.userInfo = await uploadAvatar(compressed)
    ElMessage.success('头像已更新')
  } catch {
    // 错误提示已统一处理
  } finally {
    submitting.value = false
  }
  // 返回 false 阻止 el-upload 自身的上传，统一由上面的接口处理
  return false
}

async function handleRemoveAvatar() {
  submitting.value = true
  try {
    userStore.userInfo = await removeAvatar()
    ElMessage.success('头像已删除')
  } catch {
    // 错误提示已统一处理
  } finally {
    submitting.value = false
  }
}

const profileFormRef = ref<FormInstance>()
const profileForm = reactive({ email: '', name: '' })
const profileRules: FormRules = {
  email: [
    { required: true, message: '请输入邮箱', trigger: 'blur' },
    { type: 'email', message: '邮箱格式不正确', trigger: 'blur' }
  ],
  name: [{ required: true, message: '请输入昵称', trigger: 'blur' }]
}

const passwordFormRef = ref<FormInstance>()
const passwordForm = reactive({
  current_password: '',
  password: '',
  password_confirmation: ''
})
const passwordRules: FormRules = {
  current_password: [{ required: true, message: '请输入当前密码', trigger: 'blur' }],
  password: [
    { required: true, message: '请输入新密码', trigger: 'blur' },
    { min: 8, message: '新密码至少 8 位', trigger: 'blur' },
    { pattern: /^(?=.*[A-Za-z])(?=.*\d).+$/, message: '密码需同时包含字母和数字', trigger: 'blur' }
  ],
  password_confirmation: [
    {
      validator: (_rule, value, callback) => {
        if (!value) return callback(new Error('请再次输入新密码'))
        if (value !== passwordForm.password) return callback(new Error('两次输入的密码不一致'))
        return callback()
      },
      trigger: 'blur'
    }
  ]
}

async function handleUpdateProfile() {
  if (!profileFormRef.value) return
  const valid = await profileFormRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    await updateProfile({ email: profileForm.email, name: profileForm.name })
    await userStore.fetchProfile()
    ElMessage.success('资料已更新')
  } catch {
    // 错误提示已统一处理
  } finally {
    submitting.value = false
  }
}

async function handleUpdatePassword() {
  if (!passwordFormRef.value) return
  const valid = await passwordFormRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    await updatePassword({ ...passwordForm })
    ElMessage.success('密码修改成功，请重新登录')
    userStore.reset()
    permissionStore.reset()
    router.replace('/login')
  } catch {
    // 错误提示已统一处理
  } finally {
    submitting.value = false
  }
}

// ---------- 两步验证 ----------

const otpEnabled = computed(() => Boolean(userStore.userInfo?.otp_enabled))
const otpSetupRequired = computed(() => userStore.otpSetupRequired)

const otpSetup = reactive({
  visible: false,
  loading: false,
  step: 'scan' as 'scan' | 'codes',
  secret: '',
  qrSvg: '',
  code: '',
  recoveryCodes: [] as string[]
})

const otpDisable = reactive({ visible: false, loading: false, password: '', code: '' })

// 后端返回的是 SVG 文本，转成 data URI 交给 img 渲染，避免直接 v-html 注入
const otpQrDataUri = computed(() =>
  otpSetup.qrSvg ? `data:image/svg+xml;charset=utf-8,${encodeURIComponent(otpSetup.qrSvg)}` : ''
)

const recovery = reactive({
  visible: false,
  loading: false,
  step: 'verify' as 'verify' | 'codes',
  password: '',
  code: '',
  codes: [] as string[]
})

async function openOtpSetup() {
  otpSetup.loading = true
  try {
    const result = await setupOtp()
    otpSetup.secret = result.secret
    otpSetup.qrSvg = result.qr_svg
    otpSetup.code = ''
    otpSetup.recoveryCodes = []
    otpSetup.step = 'scan'
    otpSetup.visible = true
  } catch {
    // 错误提示已统一处理
  } finally {
    otpSetup.loading = false
  }
}

async function handleConfirmOtp() {
  const code = otpSetup.code.trim()
  if (!/^\d{6}$/.test(code)) {
    ElMessage.warning('请输入验证器上的 6 位动态码')
    return
  }

  otpSetup.loading = true
  try {
    const result = await confirmOtp(code)
    otpSetup.recoveryCodes = result.recovery_codes
    otpSetup.step = 'codes'
    await userStore.fetchProfile()
    ElMessage.success('两步验证已启用')
  } catch {
    // 错误提示已统一处理
  } finally {
    otpSetup.loading = false
  }
}

function closeOtpSetup() {
  otpSetup.visible = false
  otpSetup.secret = ''
  otpSetup.qrSvg = ''
  otpSetup.code = ''
  otpSetup.recoveryCodes = []
  otpSetup.step = 'scan'
}

function openOtpDisable() {
  otpDisable.password = ''
  otpDisable.code = ''
  otpDisable.visible = true
}

async function handleDisableOtp() {
  if (!otpDisable.password) {
    ElMessage.warning('请输入当前密码')
    return
  }
  if (!otpDisable.code.trim()) {
    ElMessage.warning('请输入动态码或恢复码')
    return
  }

  otpDisable.loading = true
  try {
    await disableOtp({ password: otpDisable.password, code: otpDisable.code.trim() })
    otpDisable.visible = false
    await userStore.fetchProfile()
    ElMessage.success('两步验证已关闭')
  } catch {
    // 错误提示已统一处理
  } finally {
    otpDisable.loading = false
  }
}

function openRecoveryCodes() {
  recovery.password = ''
  recovery.code = ''
  recovery.codes = []
  recovery.step = 'verify'
  recovery.visible = true
}

async function handleRegenerateRecoveryCodes() {
  if (!recovery.password) {
    ElMessage.warning('请输入当前密码')
    return
  }
  if (!recovery.code.trim()) {
    ElMessage.warning('请输入动态码或恢复码')
    return
  }

  recovery.loading = true
  try {
    const result = await regenerateRecoveryCodes({
      password: recovery.password,
      code: recovery.code.trim()
    })
    recovery.codes = result.recovery_codes
    recovery.step = 'codes'
    ElMessage.success('恢复码已重新生成')
  } catch {
    // 错误提示已统一处理
  } finally {
    recovery.loading = false
  }
}

// ---------- Passkey ----------

const passkeys = ref<PasskeyItem[]>([])
const passkeyMax = ref(5)
const passkeyLoading = ref(false)

async function loadPasskeys() {
  try {
    const result = await fetchPasskeys()
    passkeys.value = result.items
    passkeyMax.value = result.max
  } catch {
    // 错误提示已统一处理
  }
}

async function handleAddPasskey() {
  if (!browserSupportsWebAuthn()) {
    ElMessage.warning('当前浏览器或环境不支持 Passkey')
    return
  }

  // 先让用户起名，避免注册完成后系统弹窗还没关闭就又问一次
  const nickname = await ElMessageBox.prompt('给这台设备起个名字，方便日后在列表里辨认', '绑定 Passkey', {
    inputPlaceholder: '例如：办公笔记本',
    inputValidator: (value) => (value || '').length <= 40 || '名称最多 40 个字符',
    confirmButtonText: '开始绑定',
    cancelButtonText: '取消'
  })
    .then((result) => result.value)
    .catch(() => null)
  if (nickname === null) return

  passkeyLoading.value = true
  try {
    const { options, challenge_token } = await fetchRegistrationOptions()
    const credential = await startRegistration({ optionsJSON: options }).catch(() => null)
    if (!credential) {
      ElMessage.info('已取消 Passkey 绑定')
      return
    }

    await createPasskey({
      credential,
      challenge_token,
      nickname: nickname.trim() || undefined
    })
    // 绑定 Passkey 后强制策略即解除，刷新登录态让路由守卫放行
    await Promise.all([loadPasskeys(), userStore.fetchProfile()])
    ElMessage.success('Passkey 已绑定')
  } catch {
    // 接口错误已统一提示
  } finally {
    passkeyLoading.value = false
  }
}

async function handleDeletePasskey(row: PasskeyItem) {
  const confirmed = await ElMessageBox.confirm(
    `确认解绑「${row.nickname || '该设备'}」？解绑后该设备将无法免密登录。`,
    '解绑 Passkey',
    { type: 'warning', confirmButtonText: '解绑', cancelButtonText: '取消' }
  ).catch(() => false)
  if (!confirmed) return

  try {
    await deletePasskey(row.id)
    // 解绑最后一个 Passkey 后可能重新触发强制策略，同步刷新登录态
    await Promise.all([loadPasskeys(), userStore.fetchProfile()])
    ElMessage.success('已解绑')
  } catch {
    // 错误提示已统一处理
  }
}

// ---------- 登录设备 ----------

const sessions = ref<LoginSession[]>([])
const sessionLoading = ref(false)

// User-Agent 太长，列表里只展示系统与浏览器
function describeDevice(userAgent: string | null) {
  if (!userAgent) return '未知设备'

  const system = /Windows/i.test(userAgent)
    ? 'Windows'
    : /iPhone|iPad|iPod/i.test(userAgent)
      ? 'iOS'
      : /Android/i.test(userAgent)
        ? 'Android'
        : /Mac OS X/i.test(userAgent)
          ? 'macOS'
          : /Linux/i.test(userAgent)
            ? 'Linux'
            : '未知系统'
  const browser = /Edg\//i.test(userAgent)
    ? 'Edge'
    : /Chrome\//i.test(userAgent)
      ? 'Chrome'
      : /Firefox\//i.test(userAgent)
        ? 'Firefox'
        : /Safari\//i.test(userAgent)
          ? 'Safari'
          : ''
  return browser ? `${system} · ${browser}` : system
}

async function loadSessions() {
  sessionLoading.value = true
  try {
    const result = await fetchSessions()
    sessions.value = result.items
  } catch {
    // 错误提示已统一处理
  } finally {
    sessionLoading.value = false
  }
}

async function handleRevokeSession(row: LoginSession) {
  const confirmed = await ElMessageBox.confirm(
    `确认下线「${describeDevice(row.user_agent)}」？该设备需要重新登录。`,
    '下线设备',
    { type: 'warning', confirmButtonText: '下线', cancelButtonText: '取消' }
  ).catch(() => false)
  if (!confirmed) return

  try {
    await revokeSession(row.id)
    await loadSessions()
    ElMessage.success('已下线该设备')
  } catch {
    // 错误提示已统一处理
  }
}

async function handleRevokeOtherSessions() {
  const confirmed = await ElMessageBox.confirm(
    '将下线除当前设备外的所有登录会话，其他设备需要重新登录。',
    '下线其他设备',
    { type: 'warning', confirmButtonText: '全部下线', cancelButtonText: '取消' }
  ).catch(() => false)
  if (!confirmed) return

  sessionLoading.value = true
  try {
    const result = await revokeOtherSessions()
    await loadSessions()
    ElMessage.success(`已下线其他 ${result.count} 个设备`)
  } catch {
    // 错误提示已统一处理
  } finally {
    sessionLoading.value = false
  }
}

// ---------- 最近安全活动 ----------

const securityEvents = ref<SecurityEventItem[]>([])

async function loadSecurityEvents() {
  try {
    const result = await fetchSecurityEvents()
    securityEvents.value = result.items
  } catch {
    // 错误提示已统一处理
  }
}

async function copyText(text: string) {
  if (!text) return

  try {
    await navigator.clipboard.writeText(text)
    ElMessage.success('已复制')
  } catch {
    ElMessage.warning('复制失败，请手动选择复制')
  }
}

onMounted(async () => {
  if (!userStore.userInfo) {
    await userStore.fetchProfile()
  }
  await Promise.all([loadPasskeys(), loadSessions(), loadSecurityEvents()])
  profileForm.email = userStore.userInfo?.email || ''
  profileForm.name = userStore.userInfo?.name || ''

  // 强制策略：高权限账号未绑定两步验证时，直接弹出绑定流程
  if (userStore.otpSetupRequired && !otpEnabled.value) {
    if (route.query.otp) {
      // 清掉提示参数，避免再次进入本页时重复弹窗
      router.replace({ query: {} })
    }
    await openOtpSetup()
  }
})
</script>

<style scoped>
.narrow-form {
  max-width: 460px;
}

.section-card {
  margin-top: 16px;
}

.tag-gap {
  margin: 0 8px 8px 0;
}

.current-tag {
  margin-left: 6px;
}

.event-line {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
}

.avatar-row {
  display: flex;
  align-items: center;
  gap: 16px;
}

.avatar-actions {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 8px;
}

.avatar-hint {
  margin: 0;
  color: #909399;
  font-size: 12px;
}

/* ---------- 两步验证 ---------- */

.card-header {
  display: flex;
  align-items: center;
  gap: 8px;
}

.otp-hint {
  margin: 0 0 12px;
  color: #606266;
  font-size: 13px;
  line-height: 1.7;
}

.otp-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.passkey-actions {
  margin-top: 12px;
  align-items: center;
}

.muted {
  color: var(--el-text-color-secondary);
  font-size: 12px;
}

.otp-tip {
  margin: 8px 0;
  color: #606266;
  font-size: 13px;
  line-height: 1.6;
}

.otp-qr {
  display: flex;
  justify-content: center;
  padding: 12px;
  background: #fff;
  border: 1px solid #ebeef5;
  border-radius: 8px;
}

.otp-qr :deep(svg),
.otp-qr img {
  width: 200px;
  height: 200px;
}

.otp-code-input {
  margin-top: 4px;
}

.otp-alert {
  margin-bottom: 12px;
}

.otp-field {
  margin-bottom: 12px;
}

.recovery-codes {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 8px;
  margin: 12px 0;
}

.recovery-code {
  padding: 6px 10px;
  font-family: 'SFMono-Regular', Consolas, monospace;
  font-size: 14px;
  letter-spacing: 1px;
  text-align: center;
  background: #f5f7fa;
  border-radius: 6px;
}

/* 移动端：头像行与表单项改为纵向排列 */
@media (max-width: 768px) {
  .avatar-row {
    align-items: flex-start;
    gap: 12px;
  }

  .narrow-form :deep(.el-form-item) {
    display: block;
  }

  .narrow-form :deep(.el-form-item__label) {
    width: auto !important;
    justify-content: flex-start;
    padding-bottom: 4px;
  }

  .narrow-form :deep(.el-form-item__content) {
    margin-left: 0 !important;
  }
}
</style>
