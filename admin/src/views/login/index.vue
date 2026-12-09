<template>
  <div class="login-page">
    <!-- 背景装饰层 -->
    <div class="login-bg">
      <div class="bg-blob bg-blob--teal" />
      <div class="bg-blob bg-blob--coral" />
    </div>

    <div class="login-shell">
      <!-- 左侧品牌区 -->
      <div class="login-brand">
        <span class="brand-mark">
          <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
            <circle cx="12" cy="12" r="10"/>
            <polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76"/>
          </svg>
        </span>
        <h1 class="brand-name">{{ appTitle }}</h1>
        <p class="brand-sub">Admin Console</p>
        <div class="brand-divider" />
        <p class="brand-tagline">内容社区的运营中枢，<br/>统一审核 · 角色 · 数据管理。</p>
      </div>

      <!-- 右侧登录表单 -->
      <div class="login-card-wrap">
        <el-card class="login-card" shadow="never">
          <template #header>
            <div class="login-title">
              <span>欢迎回来</span>
              <small>登录以继续管理内容平台</small>
            </div>
          </template>

          <el-form v-if="!otpStep" ref="formRef" :model="form" :rules="rules" label-position="top" @keyup.enter="handleSubmit">
            <el-form-item label="邮箱" prop="email">
              <el-input v-model="form.email" placeholder="请输入邮箱" :prefix-icon="Message" clearable />
            </el-form-item>

            <el-form-item label="密码" prop="password">
              <el-input
                v-model="form.password"
                type="password"
                placeholder="请输入密码"
                :prefix-icon="Lock"
                show-password
              />
            </el-form-item>

            <el-form-item>
              <el-button type="primary" :loading="loading" class="login-button" @click="handleSubmit">
                登 录
              </el-button>
            </el-form-item>

            <el-divider class="login-divider">或</el-divider>

            <el-button
              class="passkey-button"
              :icon="Key"
              :loading="passkeyLoading"
              @click="handlePasskeyLogin"
            >
              使用 Passkey 登录
            </el-button>
          </el-form>

          <!-- 第二步：账号开启了两步验证，输入动态码或恢复码 -->
          <el-form
            v-else
            ref="otpFormRef"
            :model="otpForm"
            :rules="otpRules"
            label-position="top"
            @keyup.enter="handleVerifyOtp"
          >
            <el-alert type="info" :closable="false" show-icon class="otp-alert">
              <template #title>
                该账号已开启两步验证，请输入验证器上的 6 位动态码；设备丢失时可输入恢复码。
              </template>
            </el-alert>

            <el-form-item label="动态验证码 / 恢复码" prop="code">
              <el-input v-model="otpForm.code" placeholder="6 位动态码或恢复码" :prefix-icon="Key" clearable />
            </el-form-item>

            <el-form-item>
              <el-button type="primary" :loading="loading" class="login-button" @click="handleVerifyOtp">
                验 证
              </el-button>
              <el-button link class="otp-back" @click="backToPassword">返回重新登录</el-button>
            </el-form-item>
          </el-form>

          <el-alert v-if="!otpStep" type="info" :closable="false" class="demo-alert" show-icon>
            <template #title>
              <div class="demo-title">演示账号</div>
              <div class="demo-accounts">
                <div><strong>超级管理员</strong>：admin@example.com / Admin@123456</div>
                <div><strong>用户管理员</strong>：manager@example.com / Manager@123456</div>
              </div>
            </template>
          </el-alert>
        </el-card>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus/es/components/message/index'
import type { FormInstance, FormRules } from 'element-plus'
import { Key, Lock, Message } from '@element-plus/icons-vue'
import { browserSupportsWebAuthn, startAuthentication } from '@simplewebauthn/browser'
import { fetchAuthenticationOptions } from '@/api/passkey'
import { usePermissionStore } from '@/stores/permission'
import { useUserStore } from '@/stores/user'

const appTitle = import.meta.env.VITE_APP_TITLE || '行迹'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const permissionStore = usePermissionStore()

const formRef = ref<FormInstance>()
const otpFormRef = ref<FormInstance>()
const loading = ref(false)
// Passkey 登录单独 loading，避免和密码登录互相锁住
const passkeyLoading = ref(false)
// 已通过密码校验、等待两步验证时，保存一次性挑战票据
const otpStep = ref(false)
const otpToken = ref('')

const form = reactive({
  email: 'admin@example.com',
  password: 'Admin@123456'
})

const otpForm = reactive({ code: '' })

const rules: FormRules = {
  email: [
    { required: true, message: '请输入邮箱', trigger: 'blur' },
    { type: 'email', message: '邮箱格式不正确', trigger: 'blur' }
  ],
  password: [{ required: true, message: '请输入密码', trigger: 'blur' }]
}

const otpRules: FormRules = {
  code: [{ required: true, message: '请输入动态验证码或恢复码', trigger: 'blur' }]
}

async function handleSubmit() {
  if (!formRef.value) return

  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  loading.value = true
  try {
    const result = await userStore.login({ email: form.email, password: form.password })
    // 账号开启两步验证：不签发 token，先拿挑战票据进入验证码环节
    if ('otp_required' in result) {
      otpToken.value = result.otp_token
      otpForm.code = ''
      otpStep.value = true
      ElMessage.info('请输入两步验证码完成登录')
      return
    }
    await finishLogin()
  } catch {
    // 错误提示已在 axios 拦截器中统一处理
  } finally {
    loading.value = false
  }
}

async function handleVerifyOtp() {
  if (!otpFormRef.value || !otpToken.value) return

  const valid = await otpFormRef.value.validate().catch(() => false)
  if (!valid) return

  loading.value = true
  try {
    await userStore.verifyOtp({ otp_token: otpToken.value, code: otpForm.code.trim() })
    await finishLogin()
  } catch {
    // 验证码错误时停留在当前步骤，便于重试
  } finally {
    loading.value = false
  }
}

/** 返回密码步骤：挑战票据作废，重新走一遍登录 */
function backToPassword() {
  otpStep.value = false
  otpToken.value = ''
  otpForm.code = ''
}

/** Passkey 免密登录：邮箱定位账号 -> 系统弹窗验签 -> 换 token */
async function handlePasskeyLogin() {
  const email = form.email.trim()
  if (!email) {
    ElMessage.warning('请先填写邮箱')
    return
  }
  if (!browserSupportsWebAuthn()) {
    ElMessage.warning('当前浏览器或环境不支持 Passkey')
    return
  }

  passkeyLoading.value = true
  try {
    const { options, challenge_token } = await fetchAuthenticationOptions(email)
    // 用户取消系统弹窗时 startAuthentication 会 reject，按取消处理即可
    const credential = await startAuthentication({ optionsJSON: options }).catch(() => null)
    if (!credential) {
      ElMessage.info('已取消 Passkey 登录')
      return
    }

    await userStore.loginWithPasskey({ credential, challenge_token })
    await finishLogin()
  } catch {
    // 接口错误已在 axios 拦截器中统一提示
  } finally {
    passkeyLoading.value = false
  }
}

async function finishLogin() {
  permissionStore.reset()
  // 高权限账号必须先完成强认证（两步验证或 Passkey），否则后端会拦截其他业务接口
  if (userStore.otpSetupRequired) {
    ElMessage.warning('你的账号权限较高，请先开启两步验证或绑定 Passkey')
    await router.replace({ path: '/profile', query: { otp: 'setup' } })
    return
  }
  ElMessage.success('登录成功')
  const redirect = (route.query.redirect as string) || '/'
  await router.replace(redirect)
}
</script>

<style scoped>
.login-page {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 100vh;
  background: var(--c-page);
  overflow: hidden;
}

/* 背景装饰 blob */
.login-bg {
  position: absolute;
  inset: 0;
  pointer-events: none;
}

.bg-blob {
  position: absolute;
  border-radius: 50%;
  filter: blur(80px);
  opacity: 0.45;
}

.bg-blob--teal {
  width: 500px;
  height: 500px;
  top: -120px;
  right: -100px;
  background: radial-gradient(circle, #0e7c86 0%, transparent 70%);
}

.bg-blob--coral {
  width: 400px;
  height: 400px;
  bottom: -120px;
  left: -80px;
  background: radial-gradient(circle, #f2795a 0%, transparent 70%);
  opacity: 0.3;
}

/* 两栏式登录区 */
.login-shell {
  position: relative;
  display: flex;
  align-items: stretch;
  width: 780px;
  max-width: calc(100vw - 48px);
  min-height: 460px;
  background: var(--c-card);
  border-radius: 20px;
  border: 1px solid var(--c-line);
  box-shadow: 0 20px 60px var(--c-shadow);
  overflow: hidden;
}

/* 左侧品牌区 */
.login-brand {
  flex: 1;
  padding: 40px 36px;
  background: var(--c-brand-gradient);
  color: #fff;
  display: flex;
  flex-direction: column;
  justify-content: center;
  position: relative;
  overflow: hidden;
}

.login-brand::before {
  content: '';
  position: absolute;
  inset: 0;
  background:
    radial-gradient(400px 300px at 80% 20%, rgba(255,255,255,0.15), transparent 60%),
    radial-gradient(300px 200px at 20% 80%, rgba(0,0,0,0.1), transparent 60%);
  pointer-events: none;
}

.brand-mark {
  position: relative;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 48px;
  height: 48px;
  border-radius: 14px;
  background: rgba(255, 255, 255, 0.2);
  backdrop-filter: blur(8px);
  box-shadow: 0 6px 20px rgba(0, 0, 0, 0.18);
}

.brand-name {
  position: relative;
  font-size: 24px;
  font-weight: 700;
  letter-spacing: 2px;
  margin: 20px 0 4px;
}

.brand-sub {
  position: relative;
  font-size: 10px;
  letter-spacing: 0.3em;
  text-transform: uppercase;
  color: rgba(255, 255, 255, 0.72);
  margin: 0;
}

.brand-divider {
  position: relative;
  width: 40px;
  height: 2px;
  background: rgba(255, 255, 255, 0.5);
  border-radius: 1px;
  margin: 28px 0 20px;
}

.brand-tagline {
  position: relative;
  font-size: 13px;
  line-height: 1.7;
  color: rgba(255, 255, 255, 0.82);
  margin: 0;
}

/* 右侧表单 */
.login-card-wrap {
  flex: 1;
  display: flex;
  align-items: center;
  padding: 32px;
}

.login-card {
  flex: 1;
  background: transparent !important;
  border: none !important;
  box-shadow: none !important;
}

.login-card :deep(.el-card__header) {
  padding: 0 0 20px;
  border-bottom: none;
  background: transparent;
}

.login-card :deep(.el-card__body) {
  padding: 0;
}

.login-title {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.login-title span {
  font-size: 20px;
  font-weight: 700;
  color: var(--c-ink-1);
}

.login-title small {
  font-size: 12px;
  color: var(--c-ink-3);
}

.login-button {
  width: 100%;
  height: 42px;
  font-size: 14px;
  font-weight: 600;
  letter-spacing: 4px;
  border-radius: 12px !important;
  background: var(--c-brand-gradient) !important;
  border: none !important;
  box-shadow: 0 6px 16px rgba(14, 124, 134, 0.35);
}

.login-button:hover {
  filter: brightness(1.05);
  box-shadow: 0 8px 22px rgba(14, 124, 134, 0.42);
}

/* Passkey 登录入口：弱化为描边按钮，避免抢走主按钮焦点 */
.login-divider {
  margin: 4px 0 14px;
}

.login-divider :deep(.el-divider__text) {
  background: transparent;
  color: var(--c-ink-3);
  font-size: 12px;
}

.passkey-button {
  width: 100%;
  height: 40px;
  border-radius: 12px;
  font-size: 13px;
}

.demo-alert {
  margin-top: 10px;
  border-radius: 12px !important;
  background: var(--el-color-primary-light-9) !important;
  border: 1px solid var(--el-color-primary-light-8) !important;
}

.demo-title {
  font-weight: 600;
  color: var(--el-color-primary-dark-2);
  margin-bottom: 4px;
}

.demo-accounts {
  font-size: 12px;
  line-height: 1.8;
  color: var(--c-ink-2);
}

/* 两步验证步骤 */
.otp-alert {
  margin-bottom: 16px;
  border-radius: 12px !important;
  line-height: 1.6;
}

.otp-back {
  margin-top: 4px;
  color: var(--c-ink-3);
}

/* 窄屏：两栏变单栏 */
@media (max-width: 680px) {
  .login-shell {
    flex-direction: column;
    width: calc(100vw - 32px);
  }
  .login-brand {
    padding: 32px 28px;
  }
  .login-card-wrap {
    padding: 24px;
  }
}
</style>
