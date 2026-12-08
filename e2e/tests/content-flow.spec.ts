import { expect, test, type APIRequestContext } from '@playwright/test'

/**
 * 关键业务链路：登录 -> 发布 -> 审核 -> 封禁。
 * 直接走真实 API（docker compose 起的 api + db + sidekiq），验证整条链路而不是单个接口。
 */
const API = process.env.API_BASE_URL || 'http://localhost:3000/api/v1'
const ADMIN = { email: 'admin@example.com', password: 'Admin@123456' }

async function adminToken(request: APIRequestContext) {
  const res = await request.post(`${API}/auth/login`, { data: ADMIN })
  expect(res.status(), '管理员登录').toBe(200)
  return (await res.json()).access_token as string
}

test('登录 -> 发布 -> 审核 -> 封禁', async ({ request }) => {
  const token = await adminToken(request)
  const auth = { Authorization: `Bearer ${token}` }

  const suffix = Date.now()
  const title = `e2e 内容 ${suffix}`
  let noteId = 0
  let userId = 0

  try {
    // 发布：新建内容默认是草稿，再提交审核
    const created = await request.post(`${API}/admin/notes`, {
      headers: auth,
      data: {
        title,
        cover_url: 'https://example.com/e2e-cover.jpg',
        cover_ratio: 1,
        avatar_color: '#7ec8d4',
        channel: '旅行',
        content: '端到端测试正文',
        sections: [{ type: 'text', title: '第一天', content: '沿着海岸线一直开' }],
      },
    })
    expect(created.status(), '新建内容').toBe(201)
    noteId = (await created.json()).id

    const submitted = await request.post(`${API}/admin/notes/${noteId}/submit`, { headers: auth })
    expect(submitted.ok(), '提交审核').toBeTruthy()

    // 审核通过后，公开详情接口能读到
    const approved = await request.post(`${API}/admin/reviews/${noteId}/approve`, { headers: auth })
    expect(approved.ok(), '审核通过').toBeTruthy()

    const detail = await request.get(`${API}/notes/${noteId}`)
    expect(detail.ok(), '公开详情').toBeTruthy()
    expect((await detail.json()).title).toBe(title)

    // 注册一个新的社区用户，并确认可以登录
    const email = `e2e_${suffix}@example.com`
    const password = 'E2ePass@123'
    const registered = await request.post(`${API}/auth/register`, {
      data: { name: 'e2e 用户', email, password, password_confirmation: password },
    })
    expect(registered.status(), '注册用户').toBe(201)
    userId = (await registered.json()).user.id

    // 封禁后无法再登录
    const banned = await request.patch(`${API}/users/${userId}/ban`, {
      headers: auth,
      data: { reason: 'e2e 测试封禁', permanent: true },
    })
    expect(banned.ok(), '封禁用户').toBeTruthy()

    const blocked = await request.post(`${API}/auth/login`, { data: { email, password } })
    expect(blocked.status(), '封禁后登录被拒').toBe(403)
  } finally {
    // 清理测试数据，避免污染开发库
    if (userId) await request.delete(`${API}/users/${userId}`, { headers: auth })
    if (noteId) await request.delete(`${API}/admin/notes/${noteId}`, { headers: auth })
  }
})
