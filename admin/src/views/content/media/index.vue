<template>
  <div class="page-container">
    <div class="page-card">
      <div class="stats-bar">
        <div class="stats-chip">
          <span class="stats-label">素材总数</span>
          <b class="stats-value">{{ stats.total_count }}</b>
        </div>
        <div class="stats-chip">
          <span class="stats-label">占用空间</span>
          <b class="stats-value">{{ formatSize(stats.total_size) }}</b>
        </div>
        <div class="stats-chip stats-chip--warning">
          <span class="stats-label">未引用</span>
          <b class="stats-value">{{ stats.unused_count }}</b>
        </div>
        <div class="stats-chip stats-chip--warning">
          <span class="stats-label">可回收空间</span>
          <b class="stats-value">{{ formatSize(stats.unused_size) }}</b>
        </div>
      </div>

      <div class="table-toolbar">
        <el-input
          v-model="query.keyword"
          placeholder="搜索文件名 / 链接"
          clearable
          style="width: 220px"
          @keyup.enter="handleSearch"
        />
        <el-select v-model="query.usage" placeholder="使用状态" style="width: 140px" @change="handleSearch">
          <el-option label="全部素材" value="all" />
          <el-option label="仅未引用" value="unused" />
        </el-select>
        <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
        <el-button :icon="Refresh" @click="handleReset">重置</el-button>

        <div class="spacer" />

        <el-button
          v-perm="'content:media:delete'"
          type="danger"
          plain
          :disabled="selectedIds.length === 0"
          @click="handleBatchDelete"
        >
          批量删除（{{ selectedIds.length }}）
        </el-button>
        <el-upload
          :show-file-list="false"
          accept="image/png,image/jpeg,image/webp"
          :http-request="handleUpload"
        >
          <el-button v-perm="'content:media:list'" type="primary" :icon="Upload" :loading="uploading">
            上传图片
          </el-button>
        </el-upload>
      </div>

      <div v-loading="loading" class="media-wrap">
        <div v-if="list.length" class="media-grid">
          <div v-for="item in list" :key="item.id" class="media-card">
            <div class="media-select">
              <el-checkbox
                :model-value="selectedIds.includes(item.id)"
                @change="toggleSelect(item.id)"
              />
            </div>
            <el-image
              class="media-thumb"
              :src="item.url"
              fit="cover"
              :preview-src-list="[item.url]"
              preview-teleported
            />
            <div class="media-info">
              <p class="media-name" :title="item.name">{{ item.name }}</p>
              <span class="media-meta">
                {{ formatSize(item.size) }}
                <template v-if="item.width && item.height"> · {{ item.width }}×{{ item.height }}</template>
              </span>
              <span class="media-meta">上传人：{{ item.uploader || '历史素材' }}</span>
            </div>
            <div class="media-footer">
              <el-tag v-if="item.references > 0" size="small" type="warning">
                被 {{ item.references }} 条引用
              </el-tag>
              <el-tag v-else size="small" type="info">未引用</el-tag>
              <div class="media-actions">
                <el-button link type="primary" @click="copyUrl(item.url)">复制链接</el-button>
                <el-tooltip
                  :content="item.references > 0 ? '被内容引用的图片不能删除' : '删除素材'"
                  :disabled="item.references === 0"
                >
                  <span>
                    <el-button
                      v-perm="'content:media:delete'"
                      link
                      type="danger"
                      :disabled="item.references > 0"
                      @click="handleDelete(item)"
                    >
                      删除
                    </el-button>
                  </span>
                </el-tooltip>
              </div>
            </div>
          </div>
        </div>
        <PageEmpty
          v-else
          title="还没有素材"
          :description="hasActiveFilter ? '换个关键词或使用状态试试' : '上传第一张图片，内容编辑时可以直接复用'"
        >
          <template #actions>
            <el-button :icon="Refresh" @click="loadList">重新加载</el-button>
            <el-upload
              :show-file-list="false"
              accept="image/png,image/jpeg,image/webp"
              :http-request="handleUpload"
            >
              <el-button v-perm="'content:media:list'" type="primary" :icon="Upload" :loading="uploading">
                上传图片
              </el-button>
            </el-upload>
          </template>
        </PageEmpty>
      </div>

      <div class="pagination-wrapper">
        <el-pagination
          v-model:current-page="query.page"
          v-model:page-size="query.per_page"
          :total="total"
          :page-sizes="[12, 24, 48]"
          layout="total, sizes, prev, pager, next"
          @current-change="loadList"
          @size-change="handleSearch"
        />
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus/es/components/message/index'
import { ElMessageBox } from 'element-plus/es/components/message-box/index'
import type { UploadRequestOptions } from 'element-plus'
import { Refresh, Search, Upload } from '@element-plus/icons-vue'
import { batchDeleteMedia, deleteMedia, fetchMedia, type MediaItem } from '@/api/media'
import { uploadNoteImage } from '@/api/note'
import PageEmpty from '@/components/PageEmpty.vue'
import { compressImage } from '@/utils/image'
import { matchesRouteQuery, queryNumber, queryString, toRouteQuery } from '@/utils/query'

const loading = ref(false)
const uploading = ref(false)
const list = ref<MediaItem[]>([])
const total = ref(0)
const selectedIds = ref<number[]>([])
const stats = reactive({
  total_count: 0,
  total_size: 0,
  unused_count: 0,
  unused_size: 0
})

const query = reactive({
  page: 1,
  per_page: 24,
  keyword: '',
  usage: 'all' as 'all' | 'unused'
})

const route = useRoute()
const router = useRouter()

const hasActiveFilter = computed(() => Boolean(query.keyword || query.usage !== 'all'))

/** 把当前筛选整理成地址栏参数 */
function buildRouteQuery() {
  return toRouteQuery(
    {
      keyword: query.keyword,
      usage: query.usage,
      page: query.page,
      per_page: query.per_page
    },
    { usage: 'all', page: 1, per_page: 24 }
  )
}

function syncRouteQuery() {
  const next = buildRouteQuery()
  if (!matchesRouteQuery(route.query, next)) {
    router.replace({ query: next })
  }
}

/** 从地址栏还原筛选 */
function restoreFromRoute() {
  query.keyword = queryString(route.query, 'keyword') ?? ''
  query.usage = queryString(route.query, 'usage') === 'unused' ? 'unused' : 'all'
  query.page = queryNumber(route.query, 'page') ?? 1
  query.per_page = queryNumber(route.query, 'per_page') ?? 24
}

async function loadList() {
  loading.value = true
  try {
    const result = await fetchMedia({
      page: query.page,
      per_page: query.per_page,
      keyword: query.keyword || undefined,
      usage: query.usage
    })
    list.value = result.items
    total.value = result.meta.total
    Object.assign(stats, result.stats)
    // 勾选跨页保留，不再按当前页裁剪；批量删除成功后统一清空
    syncRouteQuery()
  } finally {
    loading.value = false
  }
}

function handleSearch() {
  query.page = 1
  loadList()
}

function handleReset() {
  query.keyword = ''
  query.usage = 'all'
  handleSearch()
}

function toggleSelect(id: number) {
  if (selectedIds.value.includes(id)) {
    selectedIds.value = selectedIds.value.filter((item) => item !== id)
  } else {
    selectedIds.value = [...selectedIds.value, id]
  }
}

function formatSize(size: number) {
  if (size < 1024) return `${size} B`
  if (size < 1024 * 1024) return `${(size / 1024).toFixed(1)} KB`
  return `${(size / 1024 / 1024).toFixed(1)} MB`
}

/** 自定义上传：先压缩再走统一的 note_images 接口 */
async function handleUpload(options: UploadRequestOptions) {
  const file = options.file
  if (file.size > 30 * 1024 * 1024) {
    ElMessage.warning('原图不能超过 30MB，请先压缩或裁剪')
    return
  }

  uploading.value = true
  try {
    const compressed = await compressImage(file)
    await uploadNoteImage(compressed)
    ElMessage.success(compressed.size < file.size ? '图片已压缩并上传' : '图片上传成功')
    query.page = 1
    await loadList()
  } catch {
    // 错误已统一处理
  } finally {
    uploading.value = false
  }
}

async function copyUrl(url: string) {
  await navigator.clipboard.writeText(url)
  ElMessage.success('链接已复制')
}

async function handleDelete(item: MediaItem) {
  if (item.references > 0) {
    ElMessage.warning('图片正在被内容引用，请先替换内容中的图片')
    return
  }

  try {
    await ElMessageBox.confirm(`确定删除素材「${item.name}」吗？未引用的图片删除后不可恢复。`, '删除素材', {
      type: 'warning',
      confirmButtonText: '删除',
      cancelButtonText: '取消'
    })
  } catch {
    return
  }

  await deleteMedia(item.id)
  ElMessage.success('删除成功')
  loadList()
}

async function handleBatchDelete() {
  const count = selectedIds.value.length
  if (!count) return

  try {
    await ElMessageBox.confirm(
      `确定删除选中的 ${count} 张图片吗？被内容引用的图片会自动跳过。`,
      '批量删除',
      { type: 'warning', confirmButtonText: '删除', cancelButtonText: '取消' }
    )
  } catch {
    return
  }

  const result = await batchDeleteMedia(selectedIds.value)
  ElMessage.success(
    `已删除 ${result.processed} 张${result.skipped ? `，跳过 ${result.skipped} 张被引用图片` : ''}`
  )
  selectedIds.value = []
  loadList()
}

onMounted(() => {
  restoreFromRoute()
  loadList()
})

// 浏览器前进后退或外部带参数进入时，按地址栏重新加载
watch(
  () => route.query,
  () => {
    if (route.path !== '/content/media') return
    if (matchesRouteQuery(route.query, buildRouteQuery())) return
    restoreFromRoute()
    loadList()
  }
)
</script>

<style scoped>
.stats-bar {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin-bottom: 16px;
}

.stats-chip {
  display: flex;
  align-items: baseline;
  gap: 8px;
  padding: 10px 16px;
  border-radius: 12px;
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
}

.stats-chip--warning {
  background: var(--el-color-warning-light-9);
  color: var(--el-color-warning);
}

.stats-label {
  font-size: 13px;
}

.stats-value {
  font-size: 20px;
  font-weight: 700;
}

.media-wrap {
  min-height: 200px;
}

.media-grid {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 14px;
}

@media (max-width: 1280px) {
  .media-grid {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

@media (max-width: 768px) {
  .media-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

.media-card {
  position: relative;
  overflow: hidden;
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 12px;
  background: var(--el-fill-color-blank);
  transition: box-shadow 0.2s ease, transform 0.2s ease;
}

.media-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 22px var(--c-shadow);
}

.media-select {
  position: absolute;
  top: 6px;
  left: 6px;
  z-index: 2;
  padding: 0 6px;
  border-radius: 6px;
  background: rgba(255, 255, 255, 0.9);
}

.media-thumb {
  display: block;
  width: 100%;
  height: 150px;
  background: var(--el-fill-color-light);
}

.media-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: 10px 12px 4px;
}

.media-name {
  margin: 0 0 2px;
  overflow: hidden;
  color: var(--el-text-color-primary);
  font-size: 12px;
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.media-meta {
  color: var(--el-text-color-secondary);
  font-size: 12px;
}

.media-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 4px 8px 6px 12px;
}

.media-actions {
  display: flex;
  align-items: center;
}
</style>
