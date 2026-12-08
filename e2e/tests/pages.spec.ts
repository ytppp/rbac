import { expect, test } from '@playwright/test'

/**
 * 社区端页面冒烟：找回密码链路与合规页是本次新增的入口，优先保障。
 */
test.describe('社区端页面', () => {
  test('首页可正常打开', async ({ page }) => {
    await page.goto('/')
    await expect(page.getByRole('link', { name: /行迹/ }).first()).toBeVisible()
  })

  test('登录页 -> 忘记密码 -> 提交后展示统一提示', async ({ page }) => {
    await page.goto('/login')
    // 等 hydration 完成再点，避免表单未挂载时触发原生提交
    await page.waitForLoadState('networkidle')

    await page.getByRole('link', { name: '忘记密码？' }).click()
    await expect(page).toHaveURL(/\/forgot-password$/)
    await page.waitForLoadState('networkidle')

    await page.getByPlaceholder('you@example.com').fill('admin@example.com')
    await page.getByRole('button', { name: '发送重置邮件' }).click()

    // 不区分邮箱是否存在，只展示统一提示
    await expect(page.getByText('如果该邮箱已注册')).toBeVisible()
  })

  test('缺少 token 时重置密码页给出失效提示', async ({ page }) => {
    await page.goto('/reset-password')
    await expect(page.getByText('重置链接已失效')).toBeVisible()
  })

  test('隐私政策与用户协议可直接访问', async ({ page }) => {
    await page.goto('/privacy')
    await expect(page.getByRole('heading', { name: '隐私政策' })).toBeVisible()
    await expect(page.getByText('一、我们收集的信息')).toBeVisible()

    await page.goto('/terms')
    await expect(page.getByRole('heading', { name: '用户协议' })).toBeVisible()
    await expect(page.getByText('一、服务说明')).toBeVisible()
  })
})
