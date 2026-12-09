import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import { getMe, login as loginApi, logout as logoutApi, verifyOtp as verifyOtpApi } from '@/api/auth'
import { verifyPasskey as verifyPasskeyApi } from '@/api/passkey'
import { getToken, removeTokens, setTokens } from '@/utils/auth'
import type { LoginResult, UserInfo } from '@/types'

export const SUPER_ADMIN_ROLE = 'super_admin'

export const useUserStore = defineStore('user', () => {
  const token = ref(getToken())
  const userInfo = ref<UserInfo | null>(null)
  const permissions = ref<string[]>([])
  const roles = ref<string[]>([])
  // 高权限账号未绑定两步验证：由后端下发，前端据此强制进入绑定流程
  const otpSetupRequired = ref(false)

  const isSuperAdmin = computed(() => roles.value.includes(SUPER_ADMIN_ROLE))
  const displayName = computed(() => userInfo.value?.name || userInfo.value?.email || '')

  function hasPermission(code?: string | string[]): boolean {
    if (!code) return true
    if (isSuperAdmin.value) return true

    const codes = Array.isArray(code) ? code : [code]
    return codes.some((item) => permissions.value.includes(item))
  }

  function hasAllPermissions(codes: string[]): boolean {
    if (isSuperAdmin.value) return true
    return codes.every((code) => permissions.value.includes(code))
  }

  /** 登录：账号开启两步验证时返回挑战票据，由登录页继续验证 */
  async function login(payload: { email: string; password: string }) {
    const result = await loginApi(payload)
    if ('otp_required' in result) return result

    applySession(result)
    return result
  }

  /** 两步验证通过后写入登录态 */
  async function verifyOtp(payload: { otp_token: string; code: string }) {
    const result = await verifyOtpApi(payload)
    applySession(result)
    return result
  }

  /** Passkey 验签通过后写入登录态（后端直接返回正式 token） */
  async function loginWithPasskey(payload: Parameters<typeof verifyPasskeyApi>[0]) {
    const result = await verifyPasskeyApi(payload)
    applySession(result)
    return result
  }

  function applySession(result: LoginResult) {
    token.value = result.access_token
    setTokens(result.access_token, result.refresh_token)
    userInfo.value = result.user
    permissions.value = result.permissions || []
    roles.value = result.roles || []
    otpSetupRequired.value = Boolean(result.otp_setup_required)
  }

  async function fetchProfile() {
    const result = await getMe()
    userInfo.value = result.user
    permissions.value = result.permissions || []
    roles.value = result.roles || []
    otpSetupRequired.value = Boolean(result.otp_setup_required)
    return result
  }

  function reset() {
    token.value = ''
    userInfo.value = null
    permissions.value = []
    roles.value = []
    otpSetupRequired.value = false
    removeTokens()
  }

  async function logout() {
    try {
      await logoutApi()
    } catch {
      // 忽略登出接口异常，本地状态照常清理
    } finally {
      reset()
    }
  }

  return {
    token,
    userInfo,
    permissions,
    roles,
    otpSetupRequired,
    isSuperAdmin,
    displayName,
    hasPermission,
    hasAllPermissions,
    login,
    loginWithPasskey,
    verifyOtp,
    fetchProfile,
    logout,
    reset
  }
})
