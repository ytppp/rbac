import request from '@/utils/request'
import type { LoginResult } from '@/types'
import type {
  AuthenticationResponseJSON,
  PublicKeyCredentialCreationOptionsJSON,
  PublicKeyCredentialRequestOptionsJSON,
  RegistrationResponseJSON
} from '@simplewebauthn/types'

export interface PasskeyItem {
  id: number
  nickname: string | null
  last_used_at: string | null
  created_at: string
}

export interface PasskeyListResult {
  items: PasskeyItem[]
  /** 单账号可绑定的最大设备数 */
  max: number
}

export interface PasskeyOptionsResult<T> {
  options: T
  /** 服务端签发的挑战票据，验签时原样回传 */
  challenge_token: string
}

export type RegistrationOptionsResult = PasskeyOptionsResult<PublicKeyCredentialCreationOptionsJSON>
export type AuthenticationOptionsResult = PasskeyOptionsResult<PublicKeyCredentialRequestOptionsJSON>

/** 当前账号已绑定的 Passkey 列表 */
export function fetchPasskeys() {
  return request.get<never, PasskeyListResult>('/profile/passkeys')
}

/** 注册挑战：由服务端生成 challenge 并绑定当前用户 */
export function fetchRegistrationOptions() {
  return request.post<never, RegistrationOptionsResult>('/profile/passkeys/options')
}

/** 提交注册断言，服务端校验后保存公钥 */
export function createPasskey(data: {
  credential: RegistrationResponseJSON
  challenge_token: string
  nickname?: string
}) {
  return request.post<never, PasskeyItem>('/profile/passkeys', data)
}

/** 解绑指定设备 */
export function deletePasskey(id: number) {
  return request.delete<never, { message: string }>(`/profile/passkeys/${id}`)
}

/** 免密登录挑战：只返回该账号已绑定设备的凭证 ID */
export function fetchAuthenticationOptions(email: string) {
  return request.post<never, AuthenticationOptionsResult>('/auth/passkey/options', { email })
}

/** 两步验证挑战：密码登录后凭一次性票据换取设备挑战 */
export function fetchTwoFactorOptions(otpToken: string) {
  return request.post<never, AuthenticationOptionsResult>('/auth/passkey/options', { otp_token: otpToken })
}

/** 验签通过后签发 token；带 otp_token 表示「密码 + Passkey」两步验证 */
export function verifyPasskey(data: {
  credential: AuthenticationResponseJSON
  challenge_token: string
  otp_token?: string
}) {
  return request.post<never, LoginResult>('/auth/passkey/verify', data)
}
