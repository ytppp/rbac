<template>
  <div class="w-full">
    <header class="security-head">
      <p class="travel-eyebrow m-0">SECURITY</p>
      <h1 class="security-title">{{ $t('security.title') }}</h1>
      <p class="security-desc">{{ $t('security.desc') }}</p>
    </header>

    <!-- 登录设备：列出仍可访问当前账号的会话，支持单台下线 -->
    <section class="security-card">
      <div class="security-card__head">
        <h2 class="security-card__title">{{ $t('security.devices') }}</h2>
        <el-button v-if="otherCount" text size="small" @click="revokeOthers">
          {{ $t('security.logoutOthers') }}
        </el-button>
      </div>

      <ul v-if="sessions.length" class="device-list">
        <li v-for="item in sessions" :key="item.id" class="device-item">
          <div class="device-main">
            <div class="device-title">
              <span>{{ deviceLabel(item.user_agent) }}</span>
              <el-tag v-if="item.current" size="small" type="success">{{ $t('security.current') }}</el-tag>
            </div>
            <p class="device-meta">
              <span>{{ item.ip || $t('security.unknownIp') }}</span>
              <span>{{ $t('security.lastSeen', { time: formatTime(item.last_seen_at || item.created_at) }) }}</span>
            </p>
          </div>
          <el-button v-if="!item.current" text type="danger" size="small" @click="revoke(item)">
            {{ $t('security.logout') }}
          </el-button>
        </li>
      </ul>
      <el-empty v-else-if="!loading" :description="$t('security.emptyDevices')" :image-size="60" />
    </section>

    <!-- 安全活动：登录、改密、换邮箱与强认证变更的时间线 -->
    <section class="security-card">
      <h2 class="security-card__title">{{ $t('security.events') }}</h2>

      <el-timeline v-if="events.length">
        <el-timeline-item
          v-for="item in events"
          :key="item.id"
          :timestamp="formatTime(item.created_at)"
          placement="top"
        >
          <div class="event-line">
            <el-tag size="small" type="info">{{ eventLabel(item) }}</el-tag>
            <span>{{ detailText(item) }}</span>
            <span v-if="item.ip" class="event-ip">{{ item.ip }}</span>
          </div>
        </el-timeline-item>
      </el-timeline>
      <el-button
        v-if="hasMoreEvents"
        class="security-more"
        text
        :loading="loadingMore"
        @click="loadMoreEvents"
      >
        {{ $t('security.loadMore') }}
      </el-button>
      <el-empty v-else-if="!loading" :description="$t('security.emptyEvents')" :image-size="60" />
    </section>
  </div>
</template>

<script setup lang="ts">
import { ElMessageBox } from 'element-plus'
import { useAuth } from '~/composables/useAuth'

interface LoginSession {
  id: number
  ip: string | null
  user_agent: string | null
  last_seen_at: string | null
  created_at: string
  /** 是否为当前正在使用的设备 */
  current: boolean
}

interface SecurityEventItem {
  id: number
  action: string
  /** 后端下发的中文类型；英文站点用本地文案覆盖 */
  label: string
  detail: string | null
  /** 说明文案的稳定标识；有值时按当前语言渲染，避免英文站点混排中文 */
  detail_code: string | null
  ip: string | null
  created_at: string
}

const { isLoggedIn, authHeaders } = useAuth()
const { t, te } = useI18n()
const route = useRoute()
const localePath = useLocalePath()

// 账号安全页必须登录
if (!isLoggedIn.value) {
  await navigateTo(localePath({ path: '/login', query: { redirect: route.fullPath } }))
}

const sessions = ref<LoginSession[]>([])
const events = ref<SecurityEventItem[]>([])
const loading = ref(false)
const loadingMore = ref(false)
// 安全活动分页：首屏一页，底部「加载更多」按需追加
const eventMeta = ref({ page: 1, total_pages: 1 })

const hasMoreEvents = computed(() => eventMeta.value.page < eventMeta.value.total_pages)

/** 可以下线的设备数量（不含当前设备） */
const otherCount = computed(() => sessions.value.filter((item) => !item.current).length)

async function load() {
  loading.value = true
  try {
    const baseURL = useApiBase()
    const headers = authHeaders()
    const [sessionResult, eventResult] = await Promise.all([
      $fetch<{ items: LoginSession[] }>('/profile/sessions', { baseURL, headers }),
      $fetch<{ items: SecurityEventItem[]; meta: { page: number; total_pages: number } }>(
        '/profile/security_events',
        { baseURL, headers }
      ),
    ])

    sessions.value = sessionResult.items
    events.value = eventResult.items
    eventMeta.value = eventResult.meta
  } finally {
    loading.value = false
  }
}

/** 加载下一页安全活动并追加到时间线末尾 */
async function loadMoreEvents() {
  if (loadingMore.value || !hasMoreEvents.value) return

  loadingMore.value = true
  try {
    const result = await $fetch<{ items: SecurityEventItem[]; meta: { page: number; total_pages: number } }>(
      '/profile/security_events',
      {
        baseURL: useApiBase(),
        headers: authHeaders(),
        query: { page: eventMeta.value.page + 1 }
      }
    )

    events.value = [...events.value, ...result.items]
    eventMeta.value = result.meta
  } finally {
    loadingMore.value = false
  }
}

/** 从 UA 里粗略识别设备，识别不出时给兜底文案 */
function deviceLabel(userAgent: string | null) {
  const ua = userAgent || ''
  const os = ua.includes('iPhone')
    ? 'iPhone'
    : ua.includes('iPad')
      ? 'iPad'
      : ua.includes('Android')
        ? 'Android'
        : ua.includes('Mac OS X')
          ? 'macOS'
          : ua.includes('Windows')
            ? 'Windows'
            : ua.includes('Linux')
              ? 'Linux'
              : ''
  const browser = ua.includes('Edg/')
    ? 'Edge'
    : ua.includes('Firefox')
      ? 'Firefox'
      : ua.includes('Chrome')
        ? 'Chrome'
        : ua.includes('Safari')
          ? 'Safari'
          : ''

  return [os, browser].filter(Boolean).join(' · ') || t('security.unknownDevice')
}

/** 相对时间，与通知列表保持一致 */
function formatTime(value: string) {
  const diff = Date.now() - new Date(value).getTime()
  const minute = 60 * 1000
  const hour = 60 * minute
  const day = 24 * hour

  if (diff < minute) return t('time.justNow')
  if (diff < hour) return t('time.minutesAgo', { count: Math.floor(diff / minute) })
  if (diff < day) return t('time.hoursAgo', { count: Math.floor(diff / hour) })
  if (diff < 7 * day) return t('time.daysAgo', { count: Math.floor(diff / day) })

  return new Date(value).toLocaleDateString()
}

function eventLabel(item: SecurityEventItem) {
  const key = `security.actions.${item.action}`
  return te(key) ? t(key) : item.label
}

/** 说明文案：标准动作按 detail_code 翻译，其余（邮箱变更、设备名）直接展示原值 */
function detailText(item: SecurityEventItem) {
  if (item.detail_code) {
    const key = `security.details.${item.detail_code}`
    if (te(key)) return t(key)
  }

  return item.detail || t('security.eventDetailEmpty')
}

async function revoke(item: LoginSession) {
  try {
    await ElMessageBox.confirm(
      t('security.confirmLogout', { device: deviceLabel(item.user_agent) }),
      t('security.logout'),
      { type: 'warning' }
    )
  } catch {
    return
  }

  await $fetch(`/profile/sessions/${item.id}`, {
    baseURL: useApiBase(),
    method: 'DELETE',
    headers: authHeaders(),
  })
  ElMessage.success(t('security.logoutSuccess'))
  await load()
}

async function revokeOthers() {
  try {
    await ElMessageBox.confirm(
      t('security.confirmLogoutOthers', { count: otherCount.value }),
      t('security.logoutOthers'),
      { type: 'warning' }
    )
  } catch {
    return
  }

  const result = await $fetch<{ count: number }>('/profile/sessions', {
    baseURL: useApiBase(),
    method: 'DELETE',
    headers: authHeaders(),
  })
  ElMessage.success(t('security.logoutOthersSuccess', { count: result.count }))
  await load()
}

onMounted(load)
</script>

<style scoped>
.security-head {
  margin-bottom: 16px;
}

.security-title {
  margin: 6px 0 0;
  color: var(--c-ink-1);
  font-size: 24px;
  font-weight: 600;
}

.security-desc {
  margin: 6px 0 0;
  color: var(--c-ink-3);
  font-size: 13px;
}

.security-card {
  padding: 18px 20px;
  border: 1px solid var(--c-line);
  border-radius: 16px;
  background: var(--c-card);
  box-shadow: 0 8px 24px var(--c-shadow);
}

.security-card + .security-card {
  margin-top: 14px;
}

.security-card__head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}

.security-card__title {
  margin: 0 0 12px;
  color: var(--c-ink-1);
  font-size: 15px;
  font-weight: 600;
}

.security-card__head .security-card__title {
  margin-bottom: 0;
}

.device-list {
  margin: 12px 0 0;
  padding: 0;
  list-style: none;
}

.device-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 12px 0;
  border-top: 1px solid var(--c-line);
}

.device-item:first-child {
  border-top: none;
  padding-top: 0;
}

.device-main {
  min-width: 0;
}

.device-title {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--c-ink-1);
  font-size: 14px;
  font-weight: 500;
}

.device-meta {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin: 4px 0 0;
  color: var(--c-ink-3);
  font-size: 12px;
}

.event-line {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
  color: var(--c-ink-1);
  font-size: 13px;
}

.event-ip {
  color: var(--c-ink-3);
  font-size: 12px;
}
</style>
