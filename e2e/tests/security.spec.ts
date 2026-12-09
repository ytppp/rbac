import { createHmac } from 'node:crypto'
import { expect, test, type APIRequestContext, type Page } from '@playwright/test'

/**
 * 账号安全链路：社区端安全中心、多设备下线、两步验证绑定 / 关闭。
 *
 * 说明：
 *   - 开发编排里 OTP_ENABLED=false，登录本身不校验动态码，所以这里验证的是
 *     「绑定 / 关闭两步验证」的完整接口链路与安全活动留痕，而不是后台登录挑战。
 *   - Passkey 需要 admin 端页面与浏览器虚拟认证器（CDP WebAuthn），未纳入 e2e，
 *     已由后端 webauthn 相关 rspec 覆盖，手工验收见 README 部署清单。
 */
const API = process.env.API_BASE_URL || 'http://localhost:3000/api/v1'
const APP = process.env.APP_BASE_URL || 'http://localhost:3001'
const ADMIN = { email: 'admin@example.com', password: 'Admin@123456' }
const PASSWORD = 'E2ePass@123'

interface E2eUser {
  email: string
  access: string
  refresh: string
  userId: number
}

async function adminToken(request: APIRequestContext) {
  const res = await request.post(`${API}/auth/login`, { data: ADMIN })
  expect(res.status(), '管理员登录').toBe(200)
  return (await res.json()).access_token as string
}

async function registerUser(request: APIRequestContext, suffix: number): Promise<E2eUser> {
  const email = `e2e_sec_${suffix}@example.com`
  const res = await request.post(`${API}/auth/register`, {
    data: { name: 'e2e 安全', email, password: PASSWORD, password_confirmation: PASSWORD },
  })
  expect(res.status(), '注册 e2e 用户').toBe(201)

  const body = await res.json()
  return {
    email,
    access: body.access_token as string,
    refresh: body.refresh_token as string,
    userId: body.user.id as number,
  }
}

/** 清理测试账号：删除用户会级联清理会话与安全流水 */
async function cleanupUser(request: APIRequestContext, admin: string, userId: number) {
  if (userId) await request.delete(`${API}/users/${userId}`, { headers: { Authorization: `Bearer ${admin}` } })
}

/** 把 API 拿到的 token 写进社区端 cookie，模拟已登录设备 */
async function signInAs(page: Page, access: string, refresh: string) {
  await page.context().addCookies([
    { name: 'community_access_token', value: access, url: APP },
    { name: 'community_refresh_token', value: refresh, url: APP },
  ])
}

/** 与后端 ROTP 对齐的 6 位 TOTP（SHA1 / 30 秒窗口） */
function totp(secret: string) {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'
  const clean = secret.replace(/=+$/, '').toUpperCase()

  let bits = ''
  for (const char of clean) {
    const index = alphabet.indexOf(char)
    if (index >= 0) bits += index.toString(2).padStart(5, '0')
  }

  const bytes: number[] = []
  for (let i = 0; i + 8 <= bits.length; i += 8) bytes.push(Number.parseInt(bits.slice(i, i + 8), 2))

  const counter = Math.floor(Date.now() / 1000 / 30)
  const buffer = Buffer.alloc(8)
  buffer.writeUInt32BE(Math.floor(counter / 2 ** 32), 0)
  buffer.writeUInt32BE(counter % 2 ** 32, 4)

  const digest = createHmac('sha1', Buffer.from(bytes)).update(buffer).digest()
  const offset = digest[digest.length - 1] & 0x0f
  const binary = ((digest[offset] & 0x7f) << 24) | ((digest[offset + 1] & 0xff) << 16)
    | ((digest[offset + 2] & 0xff) << 8) | (digest[offset + 3] & 0xff)

  return String(binary % 1_000_000).padStart(6, '0')
}

test('顶栏进入账号安全页：当前设备标记与登录活动可见', async ({ page, request }) => {
  const suffix = Date.now()
  const admin = await adminToken(request)
  const user = await registerUser(request, suffix)

  try {
    await signInAs(page, user.access, user.refresh)
    await page.goto('/')
    await page.waitForLoadState('networkidle')

    // 顶栏头像下拉 → 账号安全
    await page.locator('.header-avatar').click()
    await page.getByText('账号安全', { exact: true }).click()
    await expect(page).toHaveURL(/\/security$/)

    await expect(page.getByRole('heading', { name: '账号安全' })).toBeVisible()
    await expect(page.getByText('当前设备')).toBeVisible()
    // 注册即登录，安全活动里应有一条登录记录
    await expect(page.locator('.event-line').first()).toContainText('登录')
  } finally {
    await cleanupUser(request, admin, user.userId)
  }
})

test('社区端退出登录后服务端会话立即失效', async ({ page, request }) => {
  const suffix = Date.now()
  const admin = await adminToken(request)
  const user = await registerUser(request, suffix)

  try {
    await signInAs(page, user.access, user.refresh)
    await page.goto('/')
    await page.waitForLoadState('networkidle')

    await page.locator('.header-avatar').click()
    await page.getByText('退出登录', { exact: true }).click()

    // 退出后顶栏回到未登录态，旧 token 在服务端也应被拒绝（会话已下线）
    await expect(page.locator('.header-avatar')).toHaveCount(0)
    await expect.poll(async () => {
      const res = await request.get(`${API}/profile/sessions`, {
        headers: { Authorization: `Bearer ${user.access}` },
      })
      return res.status()
    }).toBe(401)
  } finally {
    await cleanupUser(request, admin, user.userId)
  }
})

test('下线其他设备后，该设备的 token 立即失效', async ({ page, request }) => {
  const suffix = Date.now()
  const admin = await adminToken(request)
  const browserSession = await registerUser(request, suffix)

  try {
    // 同一账号再登录一次，得到第二台设备（旧 token 仍有效）
    const second = await request.post(`${API}/auth/login`, {
      data: { email: browserSession.email, password: PASSWORD },
    })
    expect(second.status(), '第二台设备登录').toBe(200)
    const secondAccess = (await second.json()).access_token as string

    // 浏览器使用第一台设备的 token，第二台就是「其他设备」
    await signInAs(page, browserSession.access, browserSession.refresh)
    await page.goto('/security')
    await page.waitForLoadState('networkidle')

    await page.getByRole('button', { name: '下线其他设备' }).click()
    await page.getByRole('button', { name: /确定|OK/ }).click()

    await expect(page.getByText(/已下线其他 1 个设备/)).toBeVisible()

    // 被下线的设备再访问受保护接口直接 401
    const revoked = await request.get(`${API}/profile`, {
      headers: { Authorization: `Bearer ${secondAccess}` },
    })
    expect(revoked.status(), '被下线设备的 token 已失效').toBe(401)
  } finally {
    await cleanupUser(request, admin, browserSession.userId)
  }
})

test('英文站点安全活动不混排中文说明', async ({ page, request }) => {
  const suffix = Date.now()
  const admin = await adminToken(request)
  const user = await registerUser(request, suffix)

  try {
    await signInAs(page, user.access, user.refresh)
    await page.goto('/en/security')
    await page.waitForLoadState('networkidle')

    await expect(page.getByRole('heading', { name: 'Account security' })).toBeVisible()

    // 事件类型与说明都走 i18n：注册即登录应显示 Sign-up，而不是中文「注册并登录」
    const firstEvent = page.locator('.event-line').first()
    await expect(firstEvent).toContainText('Signed in')
    await expect(firstEvent).toContainText('Sign-up')
    await expect(firstEvent).not.toContainText('登录')
  } finally {
    await cleanupUser(request, admin, user.userId)
  }
})

test('两步验证绑定与关闭：恢复码可用，安全活动完整留痕', async ({ request }) => {
  const suffix = Date.now()
  const admin = await adminToken(request)
  const user = await registerUser(request, suffix)
  const auth = { Authorization: `Bearer ${user.access}` }

  try {
    const setup = await request.post(`${API}/profile/otp/setup`, { headers: auth })
    expect(setup.status(), '获取两步验证密钥').toBe(200)
    const secret = (await setup.json()).secret as string
    expect(secret).toBeTruthy()

    const confirm = await request.post(`${API}/profile/otp/confirm`, {
      headers: auth,
      data: { code: totp(secret) },
    })
    expect(confirm.status(), '确认启用两步验证').toBe(200)
    const recoveryCodes = (await confirm.json()).recovery_codes as string[]
    expect(recoveryCodes).toHaveLength(10)

    const afterEnable = await request.get(`${API}/profile/security_events`, { headers: auth })
    expect((await afterEnable.json()).items[0].action).toBe('otp_enable')

    // 关闭需要密码 + 动态码（或恢复码）；用恢复码避开 30 秒窗口复用的限制
    const disable = await request.delete(`${API}/profile/otp`, {
      headers: auth,
      data: { password: PASSWORD, code: recoveryCodes[0] },
    })
    expect(disable.status(), '关闭两步验证').toBe(200)

    const afterDisable = await request.get(`${API}/profile/security_events`, { headers: auth })
    expect((await afterDisable.json()).items[0].action).toBe('otp_disable')
  } finally {
    await cleanupUser(request, admin, user.userId)
  }
})
