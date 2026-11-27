<template>
  <el-dialog
    v-model="visible"
    :title="note?.title || '内容详情'"
    width="760px"
    top="6vh"
    destroy-on-close
  >
    <div v-if="note" class="detail-body">
      <div class="detail-cover">
        <el-image
          v-if="note.cover_url"
          :src="note.cover_url"
          fit="contain"
          :preview-src-list="[note.cover_url]"
          preview-teleported
        />
        <div v-else class="cover-empty">暂无封面</div>
      </div>

      <div class="detail-meta">
        <el-tag size="small" :type="statusType(note.status)">{{ statusLabel(note.status) }}</el-tag>
        <span>作者：{{ note.author_name }}</span>
        <span>频道：{{ note.channel }}</span>
        <span>点赞：{{ note.likes_count }}</span>
        <span>创建：{{ formatTime(note.created_at) }}</span>
        <span>更新：{{ formatTime(note.updated_at) }}</span>
      </div>

      <div v-if="note.tags?.length" class="detail-tags">
        <el-tag v-for="tag in note.tags" :key="tag" size="small" effect="plain">{{ tag }}</el-tag>
      </div>

      <section class="detail-section">
        <h4>正文</h4>
        <div v-if="note.content" class="detail-content">{{ note.content }}</div>
        <p v-else class="muted">暂无正文</p>
      </section>

      <section v-if="note.sections?.length" class="detail-section">
        <h4>分段内容（{{ note.sections.length }} 段）</h4>
        <div v-for="(section, index) in note.sections" :key="index" class="detail-block">
          <p class="block-title">{{ section.title || `第 ${index + 1} 段` }}</p>
          <div v-if="section.content" class="detail-content">{{ section.content }}</div>
          <div v-if="section.images?.length" class="detail-images">
            <el-image
              v-for="(image, imageIndex) in section.images"
              :key="imageIndex"
              :src="image"
              fit="cover"
              :preview-src-list="section.images || []"
              preview-teleported
            />
          </div>
          <p v-if="section.origin?.name || section.destination?.name" class="detail-route">
            {{ section.origin?.name || '起点' }} → {{ section.destination?.name || '终点' }}
          </p>
        </div>
      </section>
    </div>

    <el-empty v-else description="暂无内容" :image-size="72" />
  </el-dialog>
</template>

<script setup lang="ts">
import type { AdminNote, NoteStatus } from '@/types'
import { formatTime } from '@/utils/format'

const visible = defineModel<boolean>({ required: true })
defineProps<{ note: AdminNote | null }>()

const STATUS_META: Record<NoteStatus, { label: string, type: 'success' | 'warning' | 'info' | 'danger' }> = {
  draft: { label: '草稿', type: 'info' },
  pending: { label: '待审核', type: 'warning' },
  scheduled: { label: '已排期', type: 'warning' },
  published: { label: '已发布', type: 'success' },
  archived: { label: '已下架', type: 'info' },
  rejected: { label: '已驳回', type: 'danger' }
}

function statusLabel(status: NoteStatus) {
  return STATUS_META[status]?.label ?? status
}

function statusType(status: NoteStatus) {
  return STATUS_META[status]?.type ?? 'info'
}
</script>

<style scoped>
.detail-body {
  max-height: 70vh;
  padding-right: 4px;
  overflow-y: auto;
}

.detail-cover {
  height: 220px;
  overflow: hidden;
  border-radius: 12px;
  background: var(--el-fill-color-light);
}

.detail-cover .el-image {
  width: 100%;
  height: 100%;
}

.cover-empty {
  display: flex;
  align-items: center;
  justify-content: center;
  height: 100%;
  color: var(--el-text-color-secondary);
  font-size: 13px;
}

.detail-meta {
  display: flex;
  flex-wrap: wrap;
  gap: 10px 16px;
  align-items: center;
  margin-top: 14px;
  color: var(--el-text-color-secondary);
  font-size: 13px;
}

.detail-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin-top: 10px;
}

.detail-section {
  margin-top: 18px;
}

.detail-section h4 {
  margin: 0 0 8px;
  color: var(--el-text-color-primary);
  font-size: 14px;
}

.detail-content {
  color: var(--el-text-color-regular);
  font-size: 14px;
  line-height: 1.7;
  white-space: pre-wrap;
}

.detail-block {
  padding: 12px;
  margin-bottom: 10px;
  border-radius: 10px;
  background: var(--el-fill-color-light);
}

.block-title {
  margin: 0 0 6px;
  font-size: 13px;
  font-weight: 600;
}

.detail-images {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 8px;
  margin-top: 8px;
}

.detail-images .el-image {
  width: 100%;
  height: 110px;
  border-radius: 8px;
}

.detail-route {
  margin: 8px 0 0;
  color: var(--el-text-color-secondary);
  font-size: 12px;
}

.muted {
  color: var(--el-text-color-secondary);
  font-size: 13px;
}
</style>
