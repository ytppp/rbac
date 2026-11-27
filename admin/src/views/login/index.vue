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

          <el-form ref="formRef" :model="form" :rules="rules" label-position="top" @keyup.enter="handleSubmit">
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
          </el-form>

          <el-alert type="info" :closable="false" class="demo-alert" show-icon>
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
import { Lock, Message } from '@element-plus/icons-vue'
import { usePermissionStore } from '@/stores/permission'
import { useUserStore } from '@/stores/user'

const appTitle = import.meta.env.VITE_APP_TITLE || '行迹'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const permissionStore = usePermissionStore()

const formRef = ref<FormInstance>()
const loading = ref(false)

const form = reactive({
  email: 'admin@example.com',
  password: 'Admin@123456'
})

const rules: FormRules = {
  email: [
    { required: true, message: '请输入邮箱', trigger: 'blur' },
    { type: 'email', message: '邮箱格式不正确', trigger: 'blur' }
  ],
  password: [{ required: true, message: '请输入密码', trigger: 'blur' }]
}

async function handleSubmit() {
  if (!formRef.value) return

  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  loading.value = true
  try {
    await userStore.login({ email: form.email, password: form.password })
    permissionStore.reset()
    ElMessage.success('登录成功')
    const redirect = (route.query.redirect as string) || '/'
    await router.replace(redirect)
  } catch {
    // 错误提示已在 axios 拦截器中统一处理
  } finally {
    loading.value = false
  }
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
