<template>
  <auth-shell>
    <el-form
      ref="formRef"
      :model="form"
      :rules="rules"
      label-position="top"
      @submit.prevent="handleSubmit"
    >
      <p class="travel-eyebrow mt-0 mb-8px">{{ $t('auth.resetEyebrow') }}</p>
      <h1 class="mt-0 mb-6px text-22px font-600">{{ $t('auth.resetTitle') }}</h1>
      <p class="mt-0 mb-24px text-13px text-ink-3">{{ $t('auth.resetDesc') }}</p>

      <!-- 邮件链接缺失或失效：不再渲染表单，直接给出重新获取的入口 -->
      <template v-if="!hasToken">
        <el-alert :title="$t('auth.resetInvalid')" type="error" :closable="false" show-icon class="mb-14px" />
        <NuxtLink :to="forgotLink" class="block">
          <el-button type="primary" round class="submit-btn">{{ $t('auth.forgotSubmit') }}</el-button>
        </NuxtLink>
      </template>

      <template v-else-if="done">
        <el-alert :title="$t('auth.resetSuccess')" type="success" :closable="false" show-icon class="mb-14px" />
        <NuxtLink :to="loginLink" class="block">
          <el-button type="primary" round class="submit-btn">{{ $t('auth.goLogin') }}</el-button>
        </NuxtLink>
      </template>

      <template v-else>
        <el-form-item :label="$t('auth.password')" prop="password">
          <el-input
            v-model="form.password"
            type="password"
            size="large"
            :placeholder="$t('auth.passwordNewPlaceholder')"
            show-password
            autocomplete="new-password"
          />
        </el-form-item>

        <el-form-item :label="$t('auth.confirmPassword')" prop="password_confirmation">
          <el-input
            v-model="form.password_confirmation"
            type="password"
            size="large"
            :placeholder="$t('auth.confirmPlaceholder')"
            show-password
            autocomplete="new-password"
          />
        </el-form-item>

        <el-alert v-if="error" :title="error" type="error" :closable="false" show-icon class="mb-14px" />

        <el-button type="primary" round class="submit-btn" native-type="submit" :loading="submitting">
          {{ submitting ? $t('auth.resetSubmitting') : $t('auth.resetSubmit') }}
        </el-button>
      </template>

      <p class="auth-switch">
        <NuxtLink :to="loginLink">{{ $t('auth.backToLogin') }}</NuxtLink>
      </p>
    </el-form>
  </auth-shell>
</template>

<script setup lang="ts">
import { computed, reactive, ref } from 'vue'
import type { FormInstance, FormRules } from 'element-plus'
import { useAuth } from '~/composables/useAuth'

// 与登录页一致：独立全屏布局
definePageMeta({ layout: false })

const route = useRoute()
const { t } = useI18n()
const localePath = useLocalePath()
const baseURL = useApiBase()
const { logout } = useAuth()

// token 由后端邮件链接携带：/reset-password?token=xxx
const token = computed(() => (typeof route.query.token === 'string' ? route.query.token : ''))
const hasToken = computed(() => token.value.length > 0)

const forgotLink = localePath('/forgot-password')
const loginLink = localePath('/login')

const formRef = ref<FormInstance>()
const form = reactive({ password: '', password_confirmation: '' })
const error = ref('')
const submitting = ref(false)
const done = ref(false)

const rules = computed<FormRules>(() => ({
  password: [
    {
      validator: (_rule, value, callback) => {
        if (!value) return callback(new Error(t('auth.passwordRequired')))
        if (value.length < 8) return callback(new Error(t('auth.passwordMin')))
        if (!/[A-Za-z]/.test(value) || !/\d/.test(value)) return callback(new Error(t('auth.passwordWeak')))
        return callback()
      },
      trigger: 'blur',
    },
  ],
  password_confirmation: [
    {
      validator: (_rule, value, callback) => {
        if (!value) return callback(new Error(t('auth.confirmRequired')))
        if (value !== form.password) return callback(new Error(t('auth.confirmMismatch')))
        return callback()
      },
      trigger: 'blur',
    },
  ],
}))

async function handleSubmit() {
  error.value = ''
  if (!formRef.value) return

  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    await $fetch('/auth/password/reset', {
      baseURL,
      method: 'POST',
      body: {
        token: token.value,
        password: form.password,
        password_confirmation: form.password_confirmation,
      },
    })

    // 已签发的 JWT 无法吊销：清掉本地会话，要求用新密码重新登录
    logout()
    done.value = true
  } catch (err: any) {
    error.value = err?.data?.error || t('auth.resetFailed')
  } finally {
    submitting.value = false
  }
}
</script>
