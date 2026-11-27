<template>
  <div class="page-container">
    <!-- 核心指标 -->
    <div v-loading="loading" class="stat-grid">
      <div v-for="card in cards" :key="card.label" class="stat-card" :style="{ '--card-accent': card.accent }">
        <div class="stat-head">
          <p class="stat-label">{{ card.label }}</p>
          <span class="stat-icon">
            <el-icon :size="22"><component :is="card.icon" /></el-icon>
          </span>
        </div>
        <p class="stat-value">{{ formatNumber(card.value) }}</p>
      </div>
    </div>

    <!-- 运营健康度 -->
    <div v-if="stats" class="ops-grid">
      <el-card shadow="never" class="ops-card">
        <template #header>
          <span class="card-title">内容状态分布</span>
        </template>
        <div class="status-list">
          <div v-for="item in statusRows" :key="item.key" class="status-row">
            <span class="status-name">{{ item.label }}</span>
            <div class="status-track">
              <span class="status-fill" :style="{ width: item.percent, background: item.color }" />
            </div>
            <span class="status-count">{{ item.value }}</span>
          </div>
        </div>
      </el-card>

      <el-card shadow="never" class="ops-card">
        <template #header>
          <span class="card-title">审核与举报</span>
        </template>

        <div class="metric-grid">
          <div class="metric">
            <span class="metric-label">今日审核</span>
            <b class="metric-value">{{ stats.review.today }}</b>
          </div>
          <div class="metric">
            <span class="metric-label">近 30 天通过</span>
            <b class="metric-value">{{ stats.review.approved_30d }}</b>
          </div>
          <div class="metric">
            <span class="metric-label">待审平均时长</span>
            <b class="metric-value">{{ stats.review.avg_pending_hours }}<small>h</small></b>
          </div>
          <div class="metric">
            <span class="metric-label">超时待审</span>
            <b class="metric-value metric-value--danger">{{ stats.review.overdue }}</b>
          </div>
        </div>

        <div class="channel-block">
          <p class="channel-title">举报处理</p>
          <div class="channel-tags">
            <el-tag type="warning">待处理 {{ stats.reports.pending }}</el-tag>
            <el-tag type="success">已处理 {{ stats.reports.resolved }}</el-tag>
            <el-tag type="info">已忽略 {{ stats.reports.ignored }}</el-tag>
          </div>
        </div>

        <div class="channel-block">
          <p class="channel-title">频道分布（已发布）</p>
          <div class="channel-tags">
            <el-tag v-for="item in stats.channels" :key="item.name" effect="plain">
              {{ item.name }} · {{ item.count }}
            </el-tag>
            <span v-if="!stats.channels.length" class="muted">暂无数据</span>
          </div>
        </div>
      </el-card>
    </div>

    <!-- 近 14 天趋势 -->
    <el-card shadow="never" class="trend-card">
      <template #header>
        <div class="card-head">
          <span class="card-title">近 14 天趋势</span>
          <div class="legend">
            <span><i class="dot dot--notes" /> 新增内容</span>
            <span><i class="dot dot--likes" /> 新增点赞</span>
            <span><i class="dot dot--reviewed" /> 审核处理</span>
          </div>
        </div>
      </template>

      <div v-if="stats" class="trend">
        <div v-for="day in stats.trend" :key="day.date" class="trend-col">
          <div class="trend-bars">
            <span
              class="bar bar--notes"
              :style="{ height: barHeight(day.notes) }"
              :title="`新增内容 ${day.notes}`"
            />
            <span
              class="bar bar--likes"
              :style="{ height: barHeight(day.likes) }"
              :title="`新增点赞 ${day.likes}`"
            />
            <span
              class="bar bar--reviewed"
              :style="{ height: barHeight(day.reviewed) }"
              :title="`审核处理 ${day.reviewed}`"
            />
          </div>
          <span class="trend-date">{{ day.date.slice(5) }}</span>
        </div>
      </div>
      <el-empty v-else description="暂无数据" :image-size="72" />
    </el-card>

    <!-- 当前账号信息 + 权限 -->
    <div class="info-grid">
      <el-card shadow="never" class="welcome-card">
        <template #header>
          <span class="card-title">欢迎回来，{{ userStore.displayName }}</span>
        </template>

        <el-descriptions :column="2" border>
          <el-descriptions-item label="邮箱">{{ userStore.userInfo?.email }}</el-descriptions-item>
          <el-descriptions-item label="昵称">{{ userStore.userInfo?.name }}</el-descriptions-item>
          <el-descriptions-item label="账号状态">
            {{ userStore.userInfo?.status_text }}
          </el-descriptions-item>
          <el-descriptions-item label="最近登录">
            {{ formatTime(userStore.userInfo?.last_login_at) }}
          </el-descriptions-item>
          <el-descriptions-item label="拥有角色" :span="2">
            <el-tag v-for="role in userStore.userInfo?.roles" :key="role.id" class="role-tag">
              {{ role.name }}
            </el-tag>
            <span v-if="!userStore.userInfo?.roles?.length">未分配角色</span>
          </el-descriptions-item>
        </el-descriptions>
      </el-card>

      <el-card shadow="never" class="permission-card">
        <template #header>
          <span class="card-title">我的权限码（共 {{ userStore.permissions.length }} 项）</span>
        </template>

        <div class="permission-tags">
          <el-tag
            v-for="code in userStore.permissions"
            :key="code"
            class="permission-tag"
            effect="plain"
            :type="code.includes('review') ? 'warning' : code.includes('delete') ? 'danger' : 'info'"
          >
            {{ code }}
          </el-tag>
          <el-empty v-if="!userStore.permissions.length" description="暂无权限" />
        </div>
      </el-card>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { fetchDashboardStats, type DashboardStats } from '@/api/dashboard'
import { useUserStore } from '@/stores/user'
import { formatTime } from '@/utils/format'
import {
  Document,
  View,
  EditPen,
  User,
  Star,
  WarningFilled,
} from '@element-plus/icons-vue'

const userStore = useUserStore()
const stats = ref<DashboardStats | null>(null)
const loading = ref(false)

/** 数字格式化：千分位 */
function formatNumber(n: number) {
  return n.toLocaleString()
}

const cards = computed(() => {
  if (!stats.value) return []

  return [
    { label: '内容总数', value: stats.value.notes.total, icon: Document, accent: '#0e7c86' },
    { label: '已发布', value: stats.value.notes.published, icon: View, accent: '#3fa7a5' },
    { label: '待审内容', value: stats.value.notes.pending, icon: EditPen, accent: '#f2795a' },
    { label: '用户数', value: stats.value.users.total, icon: User, accent: '#7ec8d4' },
    { label: '总点赞', value: stats.value.likes, icon: Star, accent: '#e8a87c' },
    { label: '待处理举报', value: stats.value.pending_reports, icon: WarningFilled, accent: '#c06c84' },
  ]
})

/** 柱状条高度按 14 天内的最大值归一化 */
const maxTrend = computed(() => {
  const values = stats.value?.trend.flatMap((day) => [day.notes, day.likes, day.reviewed]) ?? []
  return Math.max(1, ...values)
})

// 内容状态分布：横向条形图按最大值归一化
const STATUS_META = [
  { key: 'draft', label: '草稿', color: '#c0c4cc' },
  { key: 'pending', label: '待审', color: '#f2b705' },
  { key: 'published', label: '已发布', color: '#0e7c86' },
  { key: 'archived', label: '已下架', color: '#c06c84' },
  { key: 'rejected', label: '已驳回', color: '#f2795a' }
] as const

const statusRows = computed(() => {
  const data = stats.value?.content_status
  if (!data) return []

  const max = Math.max(1, ...STATUS_META.map((item) => data[item.key]))
  return STATUS_META.map((item) => ({
    ...item,
    value: data[item.key],
    percent: `${Math.round((data[item.key] / max) * 100)}%`
  }))
})

function barHeight(value: number) {
  return `${Math.round((value / maxTrend.value) * 100)}%`
}

onMounted(async () => {
  loading.value = true
  try {
    stats.value = await fetchDashboardStats()
  } finally {
    loading.value = false
  }
})
</script>

<style scoped>
/* ===== Stat Cards ===== */
.stat-grid {
  display: grid;
  grid-template-columns: repeat(6, minmax(0, 1fr));
  gap: 14px;
}

@media (max-width: 1280px) {
  .stat-grid {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

@media (max-width: 640px) {
  .stat-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

.stat-card {
  position: relative;
  padding: 18px 20px;
  border-radius: 14px;
  background: var(--c-card);
  border: 1px solid var(--c-line);
  box-shadow: 0 2px 8px var(--c-shadow);
  overflow: hidden;
  transition: transform 0.25s ease, box-shadow 0.25s ease;
}

.stat-card::before {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  height: 3px;
  background: var(--card-accent, var(--el-color-primary));
  border-radius: 14px 14px 0 0;
}

.stat-card:hover {
  transform: translateY(-3px);
  box-shadow: 0 10px 28px var(--c-shadow);
}

.stat-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 8px;
}

.stat-label {
  margin: 0;
  color: var(--c-ink-3);
  font-size: 12px;
  font-weight: 500;
  letter-spacing: 0.02em;
}

.stat-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 36px;
  height: 36px;
  border-radius: 10px;
  background: color-mix(in srgb, var(--card-accent, var(--el-color-primary)) 12%, transparent);
  color: var(--card-accent, var(--el-color-primary));
}

.stat-value {
  margin: 0;
  color: var(--c-ink-1);
  font-size: 26px;
  font-weight: 700;
  letter-spacing: -0.01em;
}

/* ===== Card Titles ===== */
.card-title {
  font-size: 15px;
  font-weight: 600;
  color: var(--c-ink-1);
}

/* ===== 运营健康度 ===== */
.ops-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 18px;
  margin-top: 18px;
}

@media (max-width: 1024px) {
  .ops-grid {
    grid-template-columns: 1fr;
  }
}

.status-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.status-row {
  display: grid;
  grid-template-columns: 60px 1fr 52px;
  align-items: center;
  gap: 10px;
}

.status-name {
  color: var(--c-ink-3);
  font-size: 13px;
}

.status-track {
  height: 10px;
  overflow: hidden;
  border-radius: 999px;
  background: var(--el-fill-color-light);
}

.status-fill {
  display: block;
  height: 100%;
  border-radius: 999px;
  transition: width 0.3s ease;
}

.status-count {
  color: var(--c-ink-1);
  font-size: 13px;
  font-weight: 600;
  text-align: right;
}

.metric-grid {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 12px;
}

@media (max-width: 640px) {
  .metric-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

.metric {
  display: flex;
  flex-direction: column;
  gap: 6px;
  padding: 12px;
  border-radius: 10px;
  background: var(--el-fill-color-light);
}

.metric-label {
  color: var(--c-ink-3);
  font-size: 12px;
}

.metric-value {
  color: var(--c-ink-1);
  font-size: 22px;
  font-weight: 700;
}

.metric-value small {
  margin-left: 2px;
  font-size: 12px;
  font-weight: 500;
}

.metric-value--danger {
  color: var(--el-color-danger);
}

.channel-block {
  margin-top: 14px;
}

.channel-title {
  margin: 0 0 8px;
  color: var(--c-ink-3);
  font-size: 12px;
}

.channel-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.muted {
  color: var(--c-ink-3);
  font-size: 12px;
}

/* ===== Trend Card ===== */
.trend-card,
.welcome-card,
.permission-card {
  margin-top: 18px;
}

.card-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}

.legend {
  display: flex;
  gap: 16px;
  color: var(--c-ink-3);
  font-size: 12px;
}

.legend span {
  display: inline-flex;
  align-items: center;
  gap: 6px;
}

.dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
}

.dot--notes {
  background: var(--el-color-primary);
}

.dot--likes {
  background: var(--c-accent);
}

.trend {
  display: flex;
  align-items: flex-end;
  gap: 8px;
  height: 180px;
  padding-top: 8px;
}

.trend-col {
  display: flex;
  min-width: 0;
  flex: 1;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  height: 100%;
}

.trend-bars {
  display: flex;
  width: 100%;
  height: 100%;
  align-items: flex-end;
  justify-content: center;
  gap: 3px;
}

.bar {
  width: 40%;
  min-height: 2px;
  border-radius: 4px 4px 0 0;
  transition: height 0.2s ease;
}

.bar--notes {
  background: linear-gradient(180deg, #3fa7a5 0%, #0e7c86 100%);
}

.bar--likes {
  background: linear-gradient(180deg, #f9a88f 0%, #f2795a 100%);
}

.bar--reviewed {
  background: linear-gradient(180deg, #f7d794 0%, #f2b705 100%);
}

.dot--reviewed {
  background: #f2b705;
}

.trend-date {
  color: var(--c-ink-3);
  font-size: 11px;
  white-space: nowrap;
}

/* ===== Info Grid ===== */
.info-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 18px;
}

@media (max-width: 1024px) {
  .info-grid {
    grid-template-columns: 1fr;
  }
}

/* ===== Welcome Card ===== */
.role-tag,
.permission-tag {
  margin: 0 8px 8px 0;
}

.permission-tags {
  display: flex;
  flex-wrap: wrap;
}
</style>
