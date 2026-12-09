import request from '@/utils/request'
import type { LoginResponse, LoginResult, ProfileResult, UserInfo } from '@/types'

/** 后台登录：开启两步验证的账号会先拿到 otp_required 挑战，而不是 token */
export function login(data: { email: string; password: string }) {
  return request.post<never, LoginResponse>('/auth/login', { ...data, client: 'admin' })
}

/** 两步验证：用登录挑战票据 + 动态码 / 恢复码换取正式 token */
export function verifyOtp(data: { otp_token: string; code: string }) {
  return request.post<never, LoginResult>('/auth/otp/verify', data)
}

export function logout() {
  return request.delete<never, { message: string }>('/auth/logout')
}

export function getMe() {
  return request.get<never, ProfileResult>('/auth/me')
}

export function updateProfile(data: { name?: string; email?: string }) {
  return request.patch<never, UserInfo>('/profile', data)
}

/** 上传头像（multipart），返回更新后的当前用户 */
export function uploadAvatar(file: File) {
  const form = new FormData()
  form.append('file', file)
  return request.post<never, UserInfo>('/profile/avatar', form, {
    headers: { 'Content-Type': 'multipart/form-data' }
  })
}

/** 删除头像 */
export function removeAvatar() {
  return request.delete<never, UserInfo>('/profile/avatar')
}

export function updatePassword(data: {
  current_password: string
  password: string
  password_confirmation: string
}) {
  return request.patch<never, { message: string }>('/profile/password', data)
}

// ---------- 两步验证（TOTP） ----------

export interface OtpSetupResult {
  secret: string
  otpauth_url: string
  qr_svg: string
}

export interface RecoveryCodesResult {
  message: string
  recovery_codes: string[]
}

/** 生成待确认的密钥，返回密钥、otpauth 链接与二维码 */
export function setupOtp() {
  return request.post<never, OtpSetupResult>('/profile/otp/setup')
}

/** 输入验证器上的动态码确认启用，恢复码明文只在这次响应里返回 */
export function confirmOtp(code: string) {
  return request.post<never, RecoveryCodesResult>('/profile/otp/confirm', { code })
}

/** 关闭两步验证：密码 + 动态码（或恢复码）双校验 */
export function disableOtp(data: { password: string; code: string }) {
  return request.delete<never, { message: string }>('/profile/otp', { data })
}

/** 重新生成恢复码，旧恢复码全部作废 */
export function regenerateRecoveryCodes(data: { password: string; code: string }) {
  return request.post<never, RecoveryCodesResult>('/profile/otp/recovery_codes', data)
}
