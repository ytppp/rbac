<template>
  <button type="button" class="search-trigger" :class="{ 'is-icon': isMobile }" @click="open">
    <el-icon><Search /></el-icon>
    <span v-if="!isMobile" class="search-trigger__text">搜索内容 / 用户</span>
    <kbd v-if="!isMobile" class="search-trigger__kbd">Ctrl K</kbd>
  </button>

  <el-dialog
    v-model="visible"
    width="620px"
    top="12vh"
    :show-close="false"
    class="global-search"
    @opened="focusInput"
    @closed="reset"
  >
    <el-input
      ref="inputRef"
      v-model="keyword"
      size="large"
      :prefix-icon="Search"
      placeholder="输入内容标题、作者、昵称或邮箱"
      clearable
      @input="handleInput"
    />

    <div v-loading="loading" class="search-results">
      <template v-if="trimmedKeyword">
        <div v-if="noteResults.length" class="search-group">
          <p class="search-group__title">内容</p>
          <div
            v-for="note in noteResults"
            :key="`note-${note.id}`"
            class="search-item"
            @click="go('/content/note', note.title)"
          >
            <span class="search-item__main">{{ note.title }}</span>
            <span class="search-item__meta">{{ note.author_name }} · {{ note.channel }}</span>
          </div>
        </div>

        <div v-if="userResults.length" class="search-group">
          <p class="search-group__title">用户</p>
          <div
            v-for="user in userResults"
            :key="`user-${user.id}`"
            class="search-item"
            @click="go('/system/user', user.name || user.email)"
          >
            <span class="search-item__main">{{ user.name || '未命名用户' }}</span>
            <span class="search-item__meta">{{ user.email }}</span>
          </div>
        </div>

        <p v-if="searched && !loading && !noteResults.length && !userResults.length" class="search-empty">
          没有匹配「{{ trimmedKeyword }}」的结果
        </p>
        <p v-if="!canSearchNotes && !canSearchUsers" class="search-empty">当前账号没有可搜索的内容或用户权限</p>
      </template>
      <p v-else class="search-empty">支持按标题、作者、昵称、邮箱搜索，回车前会自动联想</p>
    </div>
  </el-dialog>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { Search } from '@element-plus/icons-vue'
import { fetchNotes } from '@/api/note'
import { fetchUsers } from '@/api/user'
import { useUserStore } from '@/stores/user'
import { useMobile } from '@/utils/responsive'
import type { AdminNote, UserInfo } from '@/types'

const router = useRouter()
const userStore = useUserStore()
const { isMobile } = useMobile()

const visible = ref(false)
const keyword = ref('')
const loading = ref(false)
const searched = ref(false)
const noteResults = ref<AdminNote[]>([])
const userResults = ref<UserInfo[]>([])
const inputRef = ref<{ focus: () => void } | null>(null)

let debounceTimer: number | undefined

const trimmedKeyword = computed(() => keyword.value.trim())
const canSearchNotes = computed(() => userStore.hasPermission('content:note:list'))
const canSearchUsers = computed(() => userStore.hasPermission('system:user:list'))

function open() {
  visible.value = true
}

function focusInput() {
  inputRef.value?.focus()
}

function reset() {
  window.clearTimeout(debounceTimer)
  keyword.value = ''
  noteResults.value = []
  userResults.value = []
  searched.value = false
  loading.value = false
}

/** 输入 300ms 后再请求，避免每敲一个字都打接口 */
function handleInput() {
  window.clearTimeout(debounceTimer)
  const text = trimmedKeyword.value
  if (!text) {
    noteResults.value = []
    userResults.value = []
    searched.value = false
    return
  }
  debounceTimer = window.setTimeout(runSearch, 300)
}

async function runSearch() {
  const text = trimmedKeyword.value
  if (!text) return

  loading.value = true
  try {
    const tasks: Promise<void>[] = []

    if (canSearchNotes.value) {
      tasks.push(
        fetchNotes({ keyword: text, per_page: 5 })
          .then((result) => {
            noteResults.value = result.items
          })
          .catch(() => {
            noteResults.value = []
          })
      )
    }

    if (canSearchUsers.value) {
      tasks.push(
        fetchUsers({ keyword: text, per_page: 5 })
          .then((result) => {
            userResults.value = result.items
          })
          .catch(() => {
            userResults.value = []
          })
      )
    }

    await Promise.all(tasks)
    searched.value = true
  } finally {
    loading.value = false
  }
}

/** 跳到对应列表页，并带上 keyword 让列表直接展示搜索结果 */
function go(path: string, searchText?: string) {
  visible.value = false
  router.push({ path, query: { keyword: searchText || trimmedKeyword.value } })
}

/** Ctrl / Cmd + K 随时唤起 */
function handleShortcut(event: KeyboardEvent) {
  if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') {
    event.preventDefault()
    open()
  }
}

onMounted(() => window.addEventListener('keydown', handleShortcut))
onBeforeUnmount(() => {
  window.removeEventListener('keydown', handleShortcut)
  window.clearTimeout(debounceTimer)
})
</script>

<style scoped>
.search-trigger {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  width: 220px;
  height: 34px;
  padding: 0 10px;
  border: 1px solid var(--c-line);
  border-radius: 10px;
  background: var(--c-surface);
  color: var(--c-ink-3);
  font-size: 13px;
  cursor: pointer;
  transition: border-color 0.2s ease, background-color 0.2s ease;
}

.search-trigger:hover {
  border-color: var(--el-color-primary-light-5);
  background: var(--c-card);
}

/* 移动端只留放大镜图标，省出顶部空间 */
.search-trigger.is-icon {
  width: 34px;
  padding: 0;
  justify-content: center;
}

.search-trigger__text {
  flex: 1;
  text-align: left;
}

.search-trigger__kbd {
  padding: 1px 6px;
  border: 1px solid var(--c-line);
  border-radius: 6px;
  background: var(--c-card);
  color: var(--c-ink-3);
  font-family: inherit;
  font-size: 11px;
  white-space: nowrap;
}

.search-results {
  min-height: 120px;
  max-height: 52vh;
  margin-top: 14px;
  overflow-y: auto;
}

.search-group + .search-group {
  margin-top: 14px;
}

.search-group__title {
  margin: 0 0 6px;
  color: var(--c-ink-3);
  font-size: 12px;
}

.search-item {
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: 8px 10px;
  border-radius: 8px;
  cursor: pointer;
  transition: background-color 0.2s ease;
}

.search-item:hover {
  background: var(--c-accent-soft);
}

.search-item__main {
  overflow: hidden;
  color: var(--c-ink-1);
  font-size: 13px;
  font-weight: 500;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.search-item__meta {
  overflow: hidden;
  color: var(--c-ink-3);
  font-size: 12px;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.search-empty {
  margin: 24px 0;
  color: var(--c-ink-3);
  font-size: 13px;
  text-align: center;
}
</style>

<style>
.global-search .el-dialog__header {
  padding: 0;
  border-bottom: none;
}

.global-search .el-dialog__body {
  padding: 18px 20px 20px;
}
</style>
