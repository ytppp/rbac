import { defineConfig, devices } from '@playwright/test'

/**
 * e2e 默认打到本地 docker compose 起的服务：
 *   app  : http://localhost:3001
 *   api  : http://localhost:3000/api/v1
 * CI 里可通过 APP_BASE_URL / API_BASE_URL 覆盖。
 */
export default defineConfig({
  testDir: './tests',
  // 用例之间有「封禁用户」这类不可并行的操作，串行更稳
  fullyParallel: false,
  workers: 1,
  timeout: 30_000,
  expect: { timeout: 10_000 },
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [['list'], ['html', { open: 'never' }]] : 'list',
  use: {
    baseURL: process.env.APP_BASE_URL || 'http://localhost:3001',
    // 固定中文语言环境：i18n 会按浏览器语言跳转 /en，断言文案需要稳定
    locale: 'zh-CN',
    trace: 'retain-on-failure',
  },
  projects: [
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'] },
    },
  ],
})
