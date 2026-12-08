<template>
  <auth-shell>
    <el-form
      ref="formRef"
      :model="form"
      :rules="rules"
      label-position="top"
      @submit.prevent="handleSubmit"
    >
      <p class="travel-eyebrow mt-0 mb-8px">{{ $t('auth.forgotEyebrow') }}</p>
      <h1 class="mt-0 mb-6px text-22px font-600">{{ $t('auth.forgotTitle') }}</h1>
      <p class="mt-0 mb-24px text-13px text-ink-3">{{ $t('auth.forgotDesc') }}</p>

      <el-form-item :label="$t('auth.email')" prop="email">
        <el-input
          v-model="form.email"
          size="large"
          :placeholder="$t('auth.emailPlaceholder')"
          autocomplete="username"
          :disabled="sent"
        />
      </el-form-item>

      <!-- 提交后统一提示，不暴露邮箱是否已注册 -->
      <el-alert v-if="sent" :title="$t('auth.forgotSent')" type="success" :closable="false" show-icon class="mb-14px" />
      <el-alert v-if="error" :title="error" type="error" :closable="false" show-icon class="mb-14px" />

      <el-button
        type="primary"
        round
        class="submit-btn"
        native-type="submit"
        :loading="submitting"
        :disabled="sent"
      >
        {{ submitting ? $t('auth.forgotSubmitting') : $t('auth.forgotSubmit') }}
      </el-button>

      <p class="auth-switch">
        <NuxtLink :to="loginLink">{{ $t('auth.backToLogin') }}</NuxtLink>
      </p>
    </el-form>
  </auth-shell>
</template>

<script setup lang="ts">
import { computed, reactive, ref } from 'vue'
import type { FormInstance, FormRules } from 'element-plus'

// 与登录页一致：独立全屏布局
definePageMeta({ layout: false })

const { t } = useI18n()
const localePath = useLocalePath()
const baseURL = useApiBase()

const formRef = ref<FormInstance>()
const form = reactive({ email: '' })
const error = ref('')
const submitting = ref(false)
// 已提交：按钮置灰并展示统一提示，避免重复请求
const sent = ref(false)

const loginLink = localePath('/login')

const rules = computed<FormRules>(() => ({
  email: [
    { required: true, message: t('auth.emailRequired'), trigger: 'blur' },
    { type: 'email', message: t('auth.emailInvalid'), trigger: ['blur', 'change'] },
  ],
}))

async function handleSubmit() {
  error.value = ''
  if (!formRef.value) return

  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return

  submitting.value = true
  try {
    await $fetch('/auth/password/forgot', {
      baseURL,
      method: 'POST',
      body: { email: form.email.trim() },
    })
    sent.value = true
  } catch (err: any) {
    error.value = err?.data?.error || t('auth.forgotFailed')
  } finally {
    submitting.value = false
  }
}
</script>
