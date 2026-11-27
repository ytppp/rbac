<template>
  <div class="page-container">
    <div class="page-card">
      <div class="table-toolbar">
        <el-input
          v-model="query.keyword"
          placeholder="搜索标题 / 作者 / 频道"
          clearable
          style="width: 220px"
          @keyup.enter="handleSearch"
        />
        <el-select v-model="query.channel" placeholder="全部频道" clearable style="width: 150px">
          <el-option v-for="item in channels" :key="item" :label="item" :value="item" />
        </el-select>
        <el-select v-model="query.status" placeholder="全部状态" clearable style="width: 130px">
          <el-option v-for="item in statusOptions" :key="item.value" :label="item.label" :value="item.value" />
        </el-select>
        <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
        <el-button :icon="Refresh" @click="handleReset">重置</el-button>

        <div class="spacer" />

        <span class="page-hint">
          {{ hasReviewPrivilege ? '全部内容' : '仅显示我发布的内容' }}
        </span>
        <el-button v-perm="'content:note:list'" :icon="Download" :loading="exporting" @click="handleExport">
          导出 CSV
        </el-button>
        <el-button v-perm="'content:note:create'" type="primary" :icon="Plus" @click="openCreate">
          新增内容
        </el-button>
      </div>

      <!-- 批量操作：仅审核视角可见 -->
      <div v-if="hasReviewPrivilege" class="batch-bar">
        <span class="batch-hint">已选 {{ selectedIds.length }} 条</span>
        <el-button type="warning" plain :disabled="selectedIds.length === 0" @click="handleBatchArchive">
          批量下架
        </el-button>
        <el-button
          v-perm="'content:note:delete'"
          type="danger"
          plain
          :disabled="selectedIds.length === 0"
          @click="handleBatchDelete"
        >
          批量删除
        </el-button>
        <el-button plain :disabled="selectedIds.length === 0" @click="openBatchChannel">
          批量改频道
        </el-button>
      </div>

      <el-table
        ref="tableRef"
        v-loading="loading"
        :data="list"
        row-key="id"
        border
        stripe
        @selection-change="handleSelectionChange"
      >
        <el-table-column type="selection" width="48" :reserve-selection="true" />
        <el-table-column prop="id" label="ID" width="70" />
        <el-table-column label="封面" width="90">
          <template #default="{ row }">
            <el-image
              class="cover-thumb"
              :src="row.cover_url"
              fit="cover"
              :preview-src-list="[row.cover_url]"
              preview-teleported
            />
          </template>
        </el-table-column>
        <el-table-column prop="title" label="标题" min-width="220" show-overflow-tooltip />
        <el-table-column v-if="isWide" label="详情" width="110">
          <template #default="{ row }">
            <el-tag v-if="row.sections?.length" size="small" type="info">{{ row.sections.length }} 段</el-tag>
            <span v-else class="muted">纯图文</span>
          </template>
        </el-table-column>
        <el-table-column prop="author_name" label="作者" width="120" />
        <el-table-column prop="channel" label="频道" width="100" />
        <el-table-column label="状态" width="130">
          <template #default="{ row }">
            <el-tag size="small" :type="statusType(row.status)">{{ statusLabel(row.status) }}</el-tag>
            <div v-if="row.status === 'scheduled' && row.scheduled_at" class="muted">
              {{ formatTime(row.scheduled_at) }}
            </div>
          </template>
        </el-table-column>
        <el-table-column prop="likes_count" label="点赞数" width="90" />
        <el-table-column v-if="isWide" prop="sort" label="排序" width="80" />
        <el-table-column label="运营" width="170">
          <template #default="{ row }">
            <div class="flag-cell">
              <el-tag v-if="row.pinned" size="small" type="danger">置顶</el-tag>
              <el-tag v-if="row.recommended" size="small" type="warning">推荐</el-tag>
              <el-tag v-if="row.featured" size="small" type="success">精华</el-tag>
              <el-dropdown
                v-perm="'content:note:feature'"
                trigger="click"
                @command="handleFlagCommand(row, String($event))"
              >
                <el-button link type="primary" class="flag-trigger">调整</el-button>
                <template #dropdown>
                  <el-dropdown-menu>
                    <el-dropdown-item command="pinned">
                      {{ row.pinned ? '取消置顶' : '置顶' }}
                    </el-dropdown-item>
                    <el-dropdown-item command="recommended">
                      {{ row.recommended ? '取消推荐' : '推荐' }}
                    </el-dropdown-item>
                    <el-dropdown-item command="featured">
                      {{ row.featured ? '取消加精' : '加精' }}
                    </el-dropdown-item>
                  </el-dropdown-menu>
                </template>
              </el-dropdown>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="创建时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="200" fixed="right">
          <template #default="{ row }">
            <el-button link type="primary" @click="openDetail(row)">查看</el-button>
            <!-- 编辑：草稿/驳回态作者可编，已发布/已下架只有审核视角能 -->
            <el-button
              v-if="canEdit(row)"
              v-perm="'content:note:update'"
              link
              type="primary"
              @click="openEdit(row)"
            >
              编辑
            </el-button>
            <el-dropdown trigger="click" @command="handleRowCommand(row, String($event))">
              <el-button link type="primary" class="more-trigger">
                更多<el-icon class="more-arrow"><ArrowDown /></el-icon>
              </el-button>
              <template #dropdown>
                <el-dropdown-menu>
                  <!-- 作者在草稿/驳回态能提交，审核视角手动提交也可以 -->
                  <el-dropdown-item v-if="canSubmit(row)" v-perm="'content:note:submit'" command="submit">
                    提交审核
                  </el-dropdown-item>
                  <!-- 作者撤回待审内容 -->
                  <el-dropdown-item v-if="canWithdraw(row)" v-perm="'content:note:withdraw'" command="withdraw">
                    撤回
                  </el-dropdown-item>
                  <el-dropdown-item v-perm="'content:review:history'" command="history">审核历史</el-dropdown-item>
                  <el-dropdown-item
                    v-perm="'content:note:delete'"
                    command="delete"
                    :disabled="!canDelete(row)"
                    divided
                  >
                    删除
                  </el-dropdown-item>
                </el-dropdown-menu>
              </template>
            </el-dropdown>
          </template>
        </el-table-column>

        <template #empty>
          <PageEmpty
            :title="hasActiveFilter ? '没有符合条件的内容' : '还没有内容'"
            :description="hasActiveFilter ? '换个关键词或筛选条件试试' : '创建第一条内容后，这里会显示审核与发布状态'"
          >
            <template #actions>
              <el-button :icon="Refresh" @click="loadList">重新加载</el-button>
              <el-button v-perm="'content:note:create'" type="primary" :icon="Plus" @click="openCreate">
                新增内容
              </el-button>
            </template>
          </PageEmpty>
        </template>
      </el-table>

      <div class="pagination-wrapper">
        <el-pagination
          v-model:current-page="query.page"
          v-model:page-size="query.per_page"
          :total="total"
          :page-sizes="[10, 20, 50]"
          layout="total, sizes, prev, pager, next"
          @current-change="loadList"
          @size-change="handleSearch"
        />
      </div>
    </div>

    <!-- 新增 / 编辑：全屏抽屉，左侧编辑右侧实时预览 -->
    <el-drawer
      v-model="dialogVisible"
      :with-header="false"
      size="100%"
      direction="rtl"
      class="editor-drawer"
      append-to-body
      :close-on-click-modal="false"
      :before-close="beforeCloseEditor"
      @closed="resetForm"
    >
      <div class="editor">
        <header class="editor__head">
          <div class="editor__title">
            <span class="editor__name">{{ isCreate ? '新增内容' : '编辑内容' }}</span>
            <el-tag v-if="!isCreate" size="small" :type="statusType(originalStatus)">
              {{ statusLabel(originalStatus) }}
            </el-tag>
            <el-tag v-if="dirty" size="small" type="warning" effect="plain">未保存</el-tag>
            <el-tag v-if="draftRestored" size="small" type="info" effect="plain">已恢复本地暂存</el-tag>
          </div>
          <div class="editor__head-right">
            <span class="editor__autosave">{{ autosaveText }}</span>
            <el-button text :icon="Close" @click="requestCloseEditor">关闭</el-button>
          </div>
        </header>

        <div class="editor__body">
          <div class="editor__main">
            <el-form
              ref="formRef"
              :model="form"
              :rules="rules"
              label-width="90px"
              :scroll-to-error="true"
            >
              <div class="form-group">
                <div class="form-group__head">
                  <span class="form-group__title">基本信息</span>
                  <span class="form-group__hint">标题、频道与状态决定内容在 app 内如何归类</span>
                </div>

                <el-form-item label="标题" prop="title">
                  <el-input v-model="form.title" placeholder="请输入标题" maxlength="100" show-word-limit />
                </el-form-item>

                <el-form-item label="频道" prop="channel">
                  <el-select
                    v-model="form.channel"
                    placeholder="选择或输入新频道"
                    filterable
                    allow-create
                    default-first-option
                    style="width: 240px"
                  >
                    <el-option v-for="item in channelOptions" :key="item" :label="item" :value="item" />
                  </el-select>
                </el-form-item>

                <el-form-item label="状态">
                  <el-select v-model="form.status" style="width: 200px" :disabled="!hasReviewPrivilege">
                    <el-option v-for="item in statusOptions" :key="item.value" :label="item.label" :value="item.value" />
                  </el-select>
                  <span class="hint block">
                    {{ hasReviewPrivilege ? '审核视角可直接指定状态' : '作者提交后进入待审，通过后自动发布' }}
                  </span>
                </el-form-item>

                <el-form-item v-if="form.status === 'scheduled'" label="上线时间" prop="scheduled_at">
                  <el-date-picker
                    v-model="form.scheduled_at"
                    type="datetime"
                    placeholder="选择晚于当前时间的上线时间"
                    value-format="YYYY-MM-DDTHH:mm:ssZ"
                    :disabled-date="disablePastDate"
                    style="width: 240px"
                  />
                  <span class="hint">到点后系统自动发布，期间 app 端不可见</span>
                </el-form-item>

                <el-form-item label="标签">
                  <el-select
                    v-model="form.tags"
                    multiple
                    filterable
                    allow-create
                    default-first-option
                    :reserve-keyword="false"
                    placeholder="选择已有标签，或输入新标签后回车"
                    style="width: 420px"
                  >
                    <el-option v-for="item in tagOptions" :key="item.id" :label="item.name" :value="item.name" />
                  </el-select>
                  <span class="hint block">最多 10 个；直接输入新名称回车即可创建</span>
                </el-form-item>

              </div>

              <div class="form-group">
                <div class="form-group__head">
                  <span class="form-group__title">正文与封面</span>
                  <span class="form-group__hint">开篇正文是整篇的开场白，封面决定社区列表里的展示图</span>
                </div>

                <el-form-item label="开篇正文">
                  <el-input
                    v-model="form.content"
                    type="textarea"
                    :rows="4"
                    placeholder="可选：不绑定任何行程段的开场白 / 结尾，Markdown 格式"
                  />
                  <span class="hint block">开篇正文不绑定行程；正文章节请写进下面每一段的「段正文」</span>
                </el-form-item>

                <p class="form-subtitle">列表封面</p>
                <!-- 有上传图片时，从图片里选一张作为列表封面；没有图片时走原来的封面逻辑 -->
                <el-form-item v-if="uploadedImages.length" label="封面">
                  <div class="cover-picker">
                    <div
                      v-for="item in uploadedImages"
                      :key="item.url"
                      class="cover-option"
                      :class="{ 'is-active': form.cover_url === item.url }"
                      @click="selectCover(item.url)"
                    >
                      <img :src="item.url" :alt="`第 ${item.section} 段图片`" />
                      <span class="cover-option__tag">{{ form.cover_url === item.url ? '当前封面' : '设为封面' }}</span>
                    </div>
                  </div>
                  <span class="hint block">点击图片设为社区列表封面</span>
                </el-form-item>

                <template v-else>
                  <el-form-item label="封面地址" prop="cover_url">
                    <el-input v-model="form.cover_url" placeholder="图片直链，或下方用提示词生成" />
                  </el-form-item>

                  <el-form-item label="提示词生成">
                    <div class="gen-row">
                      <el-input v-model="genPrompt" placeholder="英文提示词，如 sunny beach..." />
                      <el-select v-model="genSize" style="width: 150px">
                        <el-option v-for="size in COVER_SIZES" :key="size" :label="size" :value="size" />
                      </el-select>
                      <el-button @click="generateCover">生成</el-button>
                    </div>
                  </el-form-item>

                  <el-form-item label="宽高比" prop="cover_ratio">
                    <el-input-number
                      v-model="form.cover_ratio"
                      :min="0.01"
                      :max="99"
                      :step="0.01"
                      :precision="4"
                    />
                    <span class="hint">封面宽 / 高，图片加载前用它占位</span>
                  </el-form-item>
                </template>

              </div>

              <div class="form-group">
                <div class="form-group__head">
                  <span class="form-group__title">行程与图片分段</span>
                  <span class="form-group__hint">拖动手柄调整顺序，段的顺序就是详情页的展示顺序</span>
                </div>
                <p class="section-tip">
                  每段 = 标题 + Markdown 正文 + 行程 + 图片；点详情页段标题会同时切换该段图片并聚焦该段地图路线。
                </p>

                <div
                  v-for="(section, index) in form.sections"
                  :key="section.key"
                  class="section-card"
                  :class="{ 'is-collapsed': section.collapsed, 'is-dragover': dragOverIndex === index }"
                  :data-section-index="index"
                  @dragover.prevent="handleSectionDragOver(index)"
                  @drop.prevent="handleSectionDrop(index)"
                >
                  <div class="section-head">
                    <span
                      class="section-drag"
                      draggable="true"
                      title="拖动排序"
                      @dragstart="handleSectionDragStart(index, $event)"
                      @dragend="handleSectionDragEnd"
                    >
                      <el-icon><Rank /></el-icon>
                    </span>
                    <span class="section-title">第 {{ index + 1 }} 段</span>
                    <span class="section-summary">{{ sectionSummary(section) }}</span>
                    <div class="section-actions">
                      <el-button link @click="toggleSection(index)">
                        {{ section.collapsed ? '展开' : '收起' }}
                      </el-button>
                      <el-button link :disabled="index === 0" @click="moveSection(index, -1)">上移</el-button>
                      <el-button
                        link
                        :disabled="index === form.sections.length - 1"
                        @click="moveSection(index, 1)"
                      >
                        下移
                      </el-button>
                      <el-button link @click="duplicateSection(index)">复制</el-button>
                      <el-button link @click="clearSection(index)">清空</el-button>
                      <el-button link type="danger" @click="removeSection(index)">删除</el-button>
                    </div>
                  </div>

                  <div v-show="!section.collapsed" class="section-body">
                    <el-form-item label="段标题">
                      <el-input
                        v-model="section.title"
                        placeholder="如：第一段 · 飞往上海（留空则不显示标题）"
                        maxlength="60"
                        show-word-limit
                      />
                    </el-form-item>

                    <el-form-item label="段正文">
                      <el-input
                        v-model="section.content"
                        type="textarea"
                        :rows="4"
                        placeholder="这一段要展示的 Markdown 内容"
                      />
                    </el-form-item>

                    <el-form-item label="交通方式">
                      <el-select v-model="section.type" style="width: 170px">
                        <el-option label="仅图片（无地图）" value="none" />
                        <el-option label="飞机" value="plane" />
                        <el-option label="驾车" value="driving" />
                        <el-option label="步行" value="walking" />
                      </el-select>
                      <el-checkbox
                        v-if="section.type !== 'none'"
                        v-model="section.completed"
                        class="section-check"
                      >
                        该段已完成
                      </el-checkbox>
                    </el-form-item>

                    <template v-if="section.type !== 'none'">
                      <el-form-item label="起点">
                        <LocationPicker v-model="section.origin" />
                      </el-form-item>

                      <el-form-item label="终点">
                        <LocationPicker v-model="section.destination" />
                      </el-form-item>

                      <el-form-item label="预计耗时">
                        <el-input-number v-model="section.duration" :min="0" :step="5" />
                        <span class="hint">分钟，留空则不展示</span>
                      </el-form-item>
                    </template>

                    <el-form-item label="该段图片">
                      <div class="upload-block">
                        <div class="upload-actions">
                          <el-upload
                            :show-file-list="false"
                            :multiple="true"
                            accept="image/png,image/jpeg,image/webp"
                            :before-upload="beforeUpload(section)"
                          >
                            <el-button :icon="Upload" :loading="uploadingCount > 0">上传图片</el-button>
                          </el-upload>
                          <span class="hint">PNG / JPEG / WebP，超过 1.5MB 自动压缩，单张不超过 5MB</span>
                        </div>

                        <div v-if="section.images.length" class="thumb-grid">
                          <div
                            v-for="(url, imageIndex) in section.images"
                            :key="`${url}-${imageIndex}`"
                            class="thumb"
                          >
                            <img :src="url" alt="分段图片" />
                            <span v-if="form.cover_url === url" class="thumb__badge">封面</span>
                            <div class="thumb__bar">
                              <button
                                type="button"
                                title="左移"
                                :disabled="imageIndex === 0"
                                @click="moveImage(section, imageIndex, -1)"
                              >
                                <el-icon><Back /></el-icon>
                              </button>
                              <button
                                type="button"
                                title="右移"
                                :disabled="imageIndex === section.images.length - 1"
                                @click="moveImage(section, imageIndex, 1)"
                              >
                                <el-icon><Right /></el-icon>
                              </button>
                              <button type="button" title="设为封面" @click="selectCover(url)">
                                <el-icon><Star /></el-icon>
                              </button>
                              <button type="button" title="删除" @click="removeImage(section, imageIndex)">
                                <el-icon><Delete /></el-icon>
                              </button>
                            </div>
                          </div>
                        </div>
                      </div>
                    </el-form-item>
                  </div>
                </div>

                <el-button class="add-section" :icon="Plus" @click="addSection">新增一段</el-button>
              </div>

              <div class="form-group">
                <div class="form-group__head">
                  <span class="form-group__title">发布设置</span>
                </div>

                <el-form-item label="作者">
                  <span class="author-text">{{ form.author_name || currentUserName }}</span>
                  <span class="hint">
                    {{ hasOwnAvatar ? '你已设置头像，后台与社区将显示你的头像' : '作者由当前登录用户决定，不可修改' }}
                  </span>
                </el-form-item>

                <el-form-item v-if="!hasOwnAvatar" label="头像颜色" prop="avatar_color">
                  <el-color-picker v-model="form.avatar_color" />
                  <span class="hint">作者无头像时，用它作为首字圆圈的底色</span>
                </el-form-item>

                <el-form-item label="排序" prop="sort">
                  <el-input-number v-model="form.sort" :min="0" />
                  <span class="hint">数值越小越靠前</span>
                </el-form-item>
              </div>
            </el-form>
          </div>

          <!-- 右侧实时预览：按 app 端卡片 + 详情页结构呈现 -->
          <aside class="editor__preview">
            <div class="preview-head">
              <span class="preview-head__title">实时预览</span>
              <span class="preview-head__hint">app 端展示效果</span>
            </div>

            <div class="preview-scroll">
              <div class="preview-card">
                <div class="preview-cover" :style="{ aspectRatio: String(previewRatio) }">
                  <img v-if="form.cover_url" :src="form.cover_url" alt="封面预览" />
                  <span v-else class="preview-cover__empty">暂无封面</span>
                </div>
                <div class="preview-card__body">
                  <p class="preview-card__title">{{ form.title || '未填写标题' }}</p>
                  <div class="preview-card__meta">
                    <span class="preview-avatar" :style="{ background: form.avatar_color }">
                      {{ authorInitial }}
                    </span>
                    <span class="preview-author">{{ form.author_name || currentUserName }}</span>
                    <span class="preview-channel">{{ form.channel || '未选频道' }}</span>
                  </div>
                  <div v-if="form.tags.length" class="preview-tags">
                    <span v-for="tag in form.tags" :key="tag" class="preview-tag">#{{ tag }}</span>
                  </div>
                </div>
              </div>

              <div class="preview-detail">
                <p class="preview-detail__title">详情页结构</p>
                <p v-if="form.content.trim()" class="preview-detail__intro">{{ excerpt(form.content) }}</p>
                <div v-for="(item, index) in previewSections" :key="index" class="preview-section">
                  <p class="preview-section__title">{{ index + 1 }}. {{ item.title || '未命名段落' }}</p>
                  <p class="preview-section__meta">
                    {{ item.trip }}<template v-if="item.images"> · {{ item.images }} 张图</template>
                  </p>
                  <p v-if="item.text" class="preview-section__text">{{ item.text }}</p>
                </div>
                <p v-if="!previewSections.length" class="preview-empty">还没有分段内容</p>
              </div>

              <div class="preview-tips">
                <p>· 封面宽高比按图片自动推算，也可手动调整</p>
                <p>· 状态选「已排期」时，到点后系统自动上线</p>
                <p>· 编辑内容会自动本地暂存，下次打开可恢复</p>
              </div>
            </div>
          </aside>
        </div>

        <footer class="editor__foot">
          <span class="editor__foot-hint">{{ footHint }}</span>
          <el-button @click="requestCloseEditor">取消</el-button>
          <el-button v-if="canSaveAsDraft" :loading="submitting" @click="handleSubmitForm({ asDraft: true })">
            保存为草稿
          </el-button>
          <el-button type="primary" :loading="submitting" @click="handleSubmitForm()">
            {{ canSaveAsDraft ? '保存并提交审核' : '保存' }}
          </el-button>
        </footer>
      </div>
    </el-drawer>

    <!-- 批量改频道 -->
    <el-dialog v-model="batchChannelDialog.visible" title="批量修改频道" width="420px">
      <el-form label-width="70px">
        <el-form-item label="频道">
          <el-select
            v-model="batchChannelDialog.channel"
            filterable
            allow-create
            default-first-option
            placeholder="选择或输入频道"
            style="width: 100%"
          >
            <el-option v-for="item in channelOptions" :key="item" :label="item" :value="item" />
          </el-select>
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="batchChannelDialog.visible = false">取消</el-button>
        <el-button type="primary" :loading="batchChannelDialog.submitting" @click="submitBatchChannel">
          确定
        </el-button>
      </template>
    </el-dialog>

    <!-- 内容详情 -->
    <NoteDetailDialog v-model="detailVisible" :note="detailNote" />

    <!-- 审核历史弹层 -->
    <el-dialog
      v-model="reviewDialog.visible"
      :title="reviewDialog.title || '审核历史'"
      width="620px"
      top="8vh"
    >
      <el-timeline v-loading="reviewDialog.loading">
        <el-timeline-item
          v-for="(item, index) in reviewDialog.items"
          :key="item.id || index"
          :timestamp="formatTime(item.created_at)"
          placement="top"
          :type="reviewItemType(item)"
        >
          <div class="review-timeline-main">
            <el-tag :type="reviewItemTagType(item)" size="small">
              {{ reviewActionLabel(item.action) }}
            </el-tag>
            <span class="review-status-change" v-if="item.from_status || item.to_status">
              {{ item.from_status ? statusLabel(item.from_status) : '—' }}
              <el-icon class="change-arrow"><ArrowRight /></el-icon>
              {{ item.to_status ? statusLabel(item.to_status) : '—' }}
            </span>
          </div>
          <div class="review-timeline-sub">
            <span class="reviewer">{{ item.reviewer_display }}</span>
            <span v-if="item.reason" class="reason">「{{ item.reason }}」</span>
          </div>
        </el-timeline-item>
      </el-timeline>
      <el-empty v-if="!reviewDialog.loading && !reviewDialog.items.length" description="暂无审核记录" />
    </el-dialog>
  </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus/es/components/message/index'
import { ElMessageBox } from 'element-plus/es/components/message-box/index'
import type { FormInstance, FormRules } from 'element-plus'
import {
  ArrowDown,
  ArrowRight,
  Back,
  Close,
  Delete,
  Download,
  Plus,
  Rank,
  Refresh,
  Right,
  Search,
  Star,
  Upload
} from '@element-plus/icons-vue'
import {
  batchNotes,
  createNote,
  deleteNote,
  fetchNoteReviews,
  fetchNotes,
  submitNote,
  updateNote,
  updateNoteFlags,
  uploadNoteImage,
  withdrawNote
} from '@/api/note'
import { fetchTags, type AdminTag } from '@/api/tag'
import { exportNotesCsv } from '@/api/export'
import NoteDetailDialog from '@/components/NoteDetailDialog.vue'
import LocationPicker from '@/components/LocationPicker.vue'
import PageEmpty from '@/components/PageEmpty.vue'
import { useUserStore } from '@/stores/user'
import { formatTime } from '@/utils/format'
import { compressImage } from '@/utils/image'
import { matchesRouteQuery, queryNumber, queryString, toRouteQuery } from '@/utils/query'
import { useWideScreen } from '@/utils/responsive'
import type {
  AdminNote,
  NotePayload,
  NoteSection,
  NoteSectionPoint,
  NoteSectionType,
  NoteStatus,
  ReviewRecord
} from '@/types'

const userStore = useUserStore()

// 是否拥有审核视角：能看全部内容、绕过状态机、审核等
const hasReviewPrivilege = computed(() =>
  userStore.isSuperAdmin || userStore.hasPermission('content:review:list')
)
const currentUserName = computed(() => userStore.displayName)
const hasOwnAvatar = computed(() => Boolean(userStore.userInfo?.avatar_url))

// 文生图服务地址，和 seed 里用的是同一个
const IMAGE_API_BASE = 'https://trae-api-cn.mchost.guru/api/ide/v1/text_to_image'
const COVER_SIZES = ['square_hd', 'square', 'portrait_4_3', 'portrait_16_9', 'landscape_4_3', 'landscape_16_9']
const SIZE_RATIOS: Record<string, number> = {
  square_hd: 1,
  square: 1,
  portrait_4_3: 0.75,
  portrait_16_9: 0.5625,
  landscape_4_3: 1.3333,
  landscape_16_9: 1.7778
}
const ALL_CHANNEL = '推荐'

interface SectionForm {
  /** 仅前端使用：拖拽排序用的稳定 key */
  key: string
  /** 仅前端使用：折叠状态 */
  collapsed: boolean
  title: string
  content: string
  type: NoteSectionType
  origin: NoteSectionPoint
  destination: NoteSectionPoint
  duration?: number
  completed: boolean
  images: string[]
}

const TRIP_LABELS: Record<NoteSectionType, string> = {
  none: '纯图文',
  plane: '飞机',
  driving: '驾车',
  walking: '步行'
}

let sectionSeed = 0
function createSectionKey() {
  sectionSeed += 1
  return `section-${Date.now()}-${sectionSeed}`
}

function createSection(): SectionForm {
  return {
    key: createSectionKey(),
    collapsed: false,
    title: '',
    content: '',
    type: 'none',
    origin: { name: '', lng: undefined, lat: undefined },
    destination: { name: '', lng: undefined, lat: undefined },
    duration: undefined,
    completed: false,
    images: []
  }
}

const loading = ref(false)
const exporting = ref(false)
const tableRef = ref()
const selected = ref<AdminNote[]>([])
const selectedIds = computed(() => selected.value.map((row) => row.id))

// 批量改频道弹层
const batchChannelDialog = reactive({
  visible: false,
  channel: '',
  submitting: false
})
const submitting = ref(false)
const uploadingCount = ref(0)
const dialogVisible = ref(false)
const isCreate = ref(true)
// 编辑前的状态：用于判断本次保存是否触发了「已发布 → 待审」
const originalStatus = ref<NoteStatus>('draft')
// 作者编辑已发布文章：可选「保存为草稿」或「保存并提交审核」
const canSaveAsDraft = computed(() =>
  !isCreate.value && !hasReviewPrivilege.value && originalStatus.value === 'published'
)
const detailVisible = ref(false)
const detailNote = ref<AdminNote | null>(null)
const list = ref<AdminNote[]>([])
const total = ref(0)
const channels = ref<string[]>([])
const tagOptions = ref<AdminTag[]>([])

// 审核历史弹层
const reviewDialog = reactive<{
  visible: boolean
  loading: boolean
  title: string
  items: ReviewRecord[]
}>({
  visible: false,
  loading: false,
  title: '',
  items: []
})

const query = reactive({
  page: 1,
  per_page: 10,
  keyword: '',
  channel: undefined as string | undefined,
  status: undefined as NoteStatus | undefined
})

const route = useRoute()
const router = useRouter()
// 窄屏隐藏「详情 / 排序」等次要列，避免表格横向溢出
const { isWide } = useWideScreen()

/** 当前是否有筛选条件，用于空态文案 */
const hasActiveFilter = computed(() => Boolean(query.keyword || query.channel || query.status))

/** 把当前筛选整理成地址栏参数（默认值不写入） */
function buildRouteQuery() {
  return toRouteQuery(
    {
      keyword: query.keyword,
      channel: query.channel,
      status: query.status,
      page: query.page,
      per_page: query.per_page
    },
    { page: 1, per_page: 10 }
  )
}

/** 同步 URL，刷新或分享后能还原当前筛选 */
function syncRouteQuery() {
  const next = buildRouteQuery()
  if (!matchesRouteQuery(route.query, next)) {
    router.replace({ query: next })
  }
}

/** 从地址栏还原筛选；非法状态回退为「全部」 */
function restoreFromRoute() {
  query.keyword = queryString(route.query, 'keyword') ?? ''
  query.channel = queryString(route.query, 'channel')
  const status = queryString(route.query, 'status')
  query.status = statusOptions.some((item) => item.value === status) ? (status as NoteStatus) : undefined
  query.page = queryNumber(route.query, 'page') ?? 1
  query.per_page = queryNumber(route.query, 'per_page') ?? 10
}

// 状态多了「已驳回」「已排期」
const statusOptions: { label: string; value: NoteStatus }[] = [
  { label: '草稿', value: 'draft' },
  { label: '待审', value: 'pending' },
  { label: '已排期', value: 'scheduled' },
  { label: '已发布', value: 'published' },
  { label: '已下架', value: 'archived' },
  { label: '已驳回', value: 'rejected' }
]

const STATUS_MAP: Record<NoteStatus, { label: string; type: 'info' | 'warning' | 'success' | 'danger' }> = {
  draft: { label: '草稿', type: 'info' },
  pending: { label: '待审', type: 'warning' },
  scheduled: { label: '已排期', type: 'warning' },
  published: { label: '已发布', type: 'success' },
  archived: { label: '已下架', type: 'danger' },
  rejected: { label: '已驳回', type: 'danger' }
}

function statusLabel(status?: NoteStatus | null) {
  if (!status) return '—'
  return STATUS_MAP[status]?.label ?? status
}
function statusType(status?: NoteStatus | null) {
  if (!status) return 'info'
  return STATUS_MAP[status]?.type ?? 'info'
}

// 审核时间线的辅助
const REVIEW_ACTION_LABELS: Record<string, string> = {
  submit: '提交审核',
  approve: '审核通过',
  reject: '审核驳回',
  withdraw: '作者撤回',
  save_draft: '作者存为草稿',
  auto_pending: '内容已更新，自动重新审核',
  archive: '强制下架',
  restore: '重新发布',
  force_publish: '管理员强制发布',
  schedule_publish: '定时发布上线',
  unschedule: '取消排期'
}
function reviewActionLabel(action: string) {
  return REVIEW_ACTION_LABELS[action] ?? action
}
function reviewItemType(item: ReviewRecord) {
  if (item.action === 'reject' || item.action === 'archive') return 'danger'
  if (item.action === 'approve' || item.action === 'restore' || item.action === 'force_publish' || item.action === 'schedule_publish') return 'success'
  if (item.action === 'auto_pending') return 'warning'
  if (item.action === 'save_draft') return 'info'
  return 'primary'
}
function reviewItemTagType(item: ReviewRecord) {
  if (item.action === 'reject' || item.action === 'archive') return 'danger'
  if (item.action === 'approve' || item.action === 'restore' || item.action === 'force_publish' || item.action === 'schedule_publish') return 'success'
  if (item.action === 'save_draft') return 'info'
  return 'warning'
}

// 按钮显隐
// 作者可编辑的状态：草稿、已发布、已驳回；待审先撤回，已下架只有审核视角能改
const EDITABLE_STATUSES: NoteStatus[] = ['draft', 'published', 'rejected']
function canEdit(row: AdminNote) {
  if (hasReviewPrivilege.value) return true
  return EDITABLE_STATUSES.includes(row.status)
}
function canSubmit(row: AdminNote) {
  // 作者或审核视角都可以提交；后端会校验归属
  return ['draft', 'rejected'].includes(row.status)
}
function canWithdraw(row: AdminNote) {
  return row.status === 'pending'
}
function canDelete(row: AdminNote) {
  // 作者不能删处罚状态的 archived；审核视角可以
  if (hasReviewPrivilege.value) return true
  return row.status !== 'archived'
}

const formRef = ref<FormInstance>()
const form = reactive({
  id: 0,
  title: '',
  cover_url: '',
  cover_ratio: 1,
  author_name: '',
  avatar_color: '#ff6b6b',
  channel: '',
  sort: 0,
  content: '',
  status: 'draft' as NoteStatus,
  scheduled_at: '',
  tags: [] as string[],
  sections: [createSection()] as SectionForm[]
})

const genPrompt = ref('')
const genSize = ref(COVER_SIZES[0])

const channelOptions = computed(() => channels.value.filter((item) => item !== ALL_CHANNEL))

const rules: FormRules = {
  title: [{ required: true, message: '请输入标题', trigger: 'blur' }],
  cover_url: [{ required: true, message: '请上传图片并选择封面，或填写封面地址', trigger: 'blur' }],
  channel: [{ required: true, message: '请选择或输入频道', trigger: 'change' }],
  cover_ratio: [{ required: true, message: '请输入宽高比', trigger: 'blur' }],
  avatar_color: [
    { required: true, message: '请选择头像颜色', trigger: 'change' },
    { pattern: /^#[0-9a-fA-F]{6}$/, message: '必须是 #RRGGBB 格式', trigger: 'change' }
  ],
  scheduled_at: [
    {
      validator: (_rule, value, callback) => {
        if (!hasReviewPrivilege.value || form.status !== 'scheduled') {
          callback()
          return
        }
        if (!value) {
          callback(new Error('请选择定时发布时间'))
          return
        }
        if (new Date(value).getTime() <= Date.now()) {
          callback(new Error('定时发布时间必须晚于当前时间'))
          return
        }
        callback()
      },
      trigger: 'change'
    }
  ]
}

const uploadedImages = computed(() =>
  form.sections.flatMap((section, index) =>
    section.images.map((url) => ({ url, section: index + 1 }))
  )
)

// ---------- 编辑器状态：未保存提示、本地暂存、实时预览 ----------

interface EditorSectionState {
  title: string
  content: string
  type: NoteSectionType
  origin: NoteSectionPoint
  destination: NoteSectionPoint
  duration?: number
  completed: boolean
  images: string[]
}

interface EditorState {
  title: string
  cover_url: string
  cover_ratio: number
  avatar_color: string
  channel: string
  sort: number
  content: string
  status: NoteStatus
  scheduled_at: string
  tags: string[]
  sections: EditorSectionState[]
}

const DRAFT_STORAGE_PREFIX = 'tracemark:note-editor:'

const dragIndex = ref<number | null>(null)
const dragOverIndex = ref<number | null>(null)
// 打开编辑器时的表单快照，用来判断是否有未保存修改
const baselineSnapshot = ref('')
const editorReady = ref(false)
const draftRestored = ref(false)
const autosaveAt = ref('')
let autosaveTimer: number | undefined

/** 只挑需要持久化的字段，折叠状态等纯 UI 状态不参与比较与暂存 */
function toEditorState(): EditorState {
  return {
    title: form.title,
    cover_url: form.cover_url,
    cover_ratio: form.cover_ratio,
    avatar_color: form.avatar_color,
    channel: form.channel,
    sort: form.sort,
    content: form.content,
    status: form.status,
    scheduled_at: form.scheduled_at,
    tags: [...form.tags],
    sections: form.sections.map((section) => ({
      title: section.title,
      content: section.content,
      type: section.type,
      origin: { ...section.origin },
      destination: { ...section.destination },
      duration: section.duration,
      completed: section.completed,
      images: [...section.images]
    }))
  }
}

const formSnapshot = computed(() => JSON.stringify(toEditorState()))
const dirty = computed(() => editorReady.value && formSnapshot.value !== baselineSnapshot.value)

function markBaseline() {
  baselineSnapshot.value = formSnapshot.value
  editorReady.value = true
}

const autosaveText = computed(() =>
  autosaveAt.value ? `本地暂存于 ${autosaveAt.value}` : '编辑中会自动本地暂存'
)

const footHint = computed(() => {
  if (isCreate.value) return '新建内容默认保存为草稿，可再提交审核'
  if (hasReviewPrivilege.value) return '审核视角可直接指定状态保存'
  return '已发布内容修改后会重新进入审核'
})

const previewRatio = computed(() => {
  const ratio = form.cover_ratio
  return Number.isFinite(ratio) && ratio > 0 ? ratio : 1
})

const authorInitial = computed(() => {
  const name = (form.author_name || currentUserName.value || '?').trim()
  return name.slice(0, 1).toUpperCase()
})

const previewSections = computed(() =>
  form.sections
    .filter((section) => section.title.trim() || section.content.trim() || section.images.length || section.type !== 'none')
    .map((section) => ({
      title: section.title.trim(),
      text: section.content.trim() ? excerpt(section.content) : '',
      images: section.images.length,
      trip: section.type === 'none'
        ? TRIP_LABELS.none
        : `${TRIP_LABELS[section.type]}${section.origin.name ? ` · ${section.origin.name}` : ''}${
          section.destination.name ? ` → ${section.destination.name}` : ''
        }`
    }))
)

function excerpt(text: string, max = 60) {
  const plain = text.replace(/\s+/g, ' ').trim()
  return plain.length > max ? `${plain.slice(0, max)}…` : plain
}

function sectionSummary(section: SectionForm) {
  const parts: string[] = []
  const title = section.title.trim()
  if (title) parts.push(title)
  else if (section.content.trim()) parts.push(excerpt(section.content, 20))
  if (section.type !== 'none') parts.push(TRIP_LABELS[section.type])
  if (section.images.length) parts.push(`${section.images.length} 张图`)
  return parts.length ? parts.join(' · ') : '空白段落'
}

function draftStorageKey() {
  return `${DRAFT_STORAGE_PREFIX}${isCreate.value ? 'new' : form.id}`
}

function formatDraftTime(timestamp?: number) {
  return timestamp ? new Date(timestamp).toLocaleString('zh-CN', { hour12: false }) : '上次'
}

function saveLocalDraft() {
  if (!editorReady.value) return
  try {
    localStorage.setItem(draftStorageKey(), JSON.stringify({ savedAt: Date.now(), state: toEditorState() }))
    autosaveAt.value = new Date().toLocaleTimeString('zh-CN', { hour12: false })
  } catch {
    // 隐私模式下 localStorage 不可用，忽略即可
  }
}

function clearLocalDraft() {
  try {
    localStorage.removeItem(draftStorageKey())
  } catch {
    // 同上，清理失败不影响关闭
  }
}

function applyEditorState(state: Partial<EditorState>) {
  if (typeof state.title === 'string') form.title = state.title
  if (typeof state.cover_url === 'string') form.cover_url = state.cover_url
  if (typeof state.cover_ratio === 'number') form.cover_ratio = state.cover_ratio
  if (typeof state.avatar_color === 'string') form.avatar_color = state.avatar_color
  if (typeof state.channel === 'string') form.channel = state.channel
  if (typeof state.sort === 'number') form.sort = state.sort
  if (typeof state.content === 'string') form.content = state.content
  if (state.status && state.status in STATUS_MAP) form.status = state.status
  if (typeof state.scheduled_at === 'string') form.scheduled_at = state.scheduled_at
  if (Array.isArray(state.tags)) form.tags = [...state.tags]

  if (Array.isArray(state.sections) && state.sections.length) {
    form.sections = state.sections.map((section) => ({
      key: createSectionKey(),
      collapsed: false,
      title: section.title ?? '',
      content: section.content ?? '',
      type: section.type ?? 'none',
      origin: { ...(section.origin ?? {}) },
      destination: { ...(section.destination ?? {}) },
      duration: section.duration,
      completed: Boolean(section.completed),
      images: [...(section.images ?? [])]
    }))
  }
}

/** 打开编辑器时尝试恢复上一次未保存的本地暂存 */
async function restoreLocalDraft() {
  draftRestored.value = false

  let raw: string | null = null
  try {
    raw = localStorage.getItem(draftStorageKey())
  } catch {
    return
  }
  if (!raw) return

  let parsed: { savedAt?: number; state?: Partial<EditorState> } | null = null
  try {
    parsed = JSON.parse(raw) as { savedAt?: number; state?: Partial<EditorState> }
  } catch {
    clearLocalDraft()
    return
  }
  if (!parsed?.state) {
    clearLocalDraft()
    return
  }
  // 和当前内容一致就没有恢复的必要
  if (JSON.stringify(parsed.state) === formSnapshot.value) return

  try {
    await ElMessageBox.confirm(
      `检测到 ${formatDraftTime(parsed.savedAt)} 本地暂存的未保存内容，是否恢复？`,
      '恢复本地草稿',
      { confirmButtonText: '恢复', cancelButtonText: '忽略', type: 'info' }
    )
  } catch {
    clearLocalDraft()
    return
  }

  applyEditorState(parsed.state)
  draftRestored.value = true
  ElMessage.info('已恢复本地暂存内容')
}

/** 关闭前的未保存确认 */
async function confirmDiscard() {
  if (!dirty.value) return true
  try {
    await ElMessageBox.confirm(
      '有未保存的修改，关闭后会丢弃这些修改，确定关闭吗？',
      '未保存的修改',
      { confirmButtonText: '放弃修改', cancelButtonText: '继续编辑', type: 'warning' }
    )
    return true
  } catch {
    return false
  }
}

async function requestCloseEditor() {
  if (!(await confirmDiscard())) return
  clearLocalDraft()
  dialogVisible.value = false
}

async function beforeCloseEditor(done: () => void) {
  if (!(await confirmDiscard())) return
  clearLocalDraft()
  done()
}

/** 提交校验失败时，把用户带到出问题的分段 */
function focusSection(index: number) {
  const section = form.sections[index]
  if (section) section.collapsed = false
  nextTick(() => {
    const el = document.querySelector(`.section-card[data-section-index="${index}"]`)
    el?.scrollIntoView({ behavior: 'smooth', block: 'center' })
  })
}

function toggleSection(index: number) {
  const section = form.sections[index]
  if (section) section.collapsed = !section.collapsed
}

function duplicateSection(index: number) {
  const source = form.sections[index]
  if (!source) return
  form.sections.splice(index + 1, 0, {
    ...source,
    key: createSectionKey(),
    collapsed: false,
    origin: { ...source.origin },
    destination: { ...source.destination },
    images: [...source.images]
  })
}

function clearSection(index: number) {
  const current = form.sections[index]
  if (!current) return
  const coverRemoved = Boolean(form.cover_url) && current.images.includes(form.cover_url)
  form.sections[index] = createSection()
  if (coverRemoved) resetCover()
}

function handleSectionDragStart(index: number, event: DragEvent) {
  dragIndex.value = index
  if (event.dataTransfer) event.dataTransfer.effectAllowed = 'move'
}

function handleSectionDragOver(index: number) {
  if (dragIndex.value === null) return
  dragOverIndex.value = index
}

function handleSectionDrop(index: number) {
  const from = dragIndex.value
  dragIndex.value = null
  dragOverIndex.value = null
  if (from === null || from === index) return
  const [moved] = form.sections.splice(from, 1)
  if (moved) form.sections.splice(index, 0, moved)
}

function handleSectionDragEnd() {
  dragIndex.value = null
  dragOverIndex.value = null
}

// 表单有任何改动就延迟写入本地暂存
watch(formSnapshot, () => {
  if (!editorReady.value || !dialogVisible.value) return
  window.clearTimeout(autosaveTimer)
  autosaveTimer = window.setTimeout(saveLocalDraft, 800)
})

// 刷新或关闭浏览器时提醒未保存
function handleBeforeUnload(event: BeforeUnloadEvent) {
  if (!dialogVisible.value || !dirty.value) return
  event.preventDefault()
  event.returnValue = ''
}

async function loadList() {
  loading.value = true
  try {
    const result = await fetchNotes({
      page: query.page,
      per_page: query.per_page,
      keyword: query.keyword || undefined,
      channel: query.channel,
      status: query.status
    })
    list.value = result.items
    channels.value = result.channels
    total.value = result.meta.total
    // 勾选跨页保留，这里不再清空；批量操作成功后再手动清空
    syncRouteQuery()
  } finally {
    loading.value = false
  }
}

function handleSearch() {
  query.page = 1
  loadList()
}

/** 按当前筛选条件导出内容 CSV */
async function handleExport() {
  exporting.value = true
  try {
    await exportNotesCsv({
      keyword: query.keyword || undefined,
      channel: query.channel,
      status: query.status
    })
    ElMessage.success('导出已开始')
  } finally {
    exporting.value = false
  }
}

function handleReset() {
  query.keyword = ''
  query.channel = undefined
  query.status = undefined
  handleSearch()
}

function handleSelectionChange(rows: AdminNote[]) {
  selected.value = rows
}

/** 操作列「更多」下拉：按命令分发到原有处理函数 */
function handleRowCommand(row: AdminNote, command: string) {
  if (command === 'submit') {
    handleSubmit(row)
    return
  }
  if (command === 'withdraw') {
    handleWithdraw(row)
    return
  }
  if (command === 'history') {
    openReviewHistory(row)
    return
  }
  if (command === 'delete') {
    handleDelete(row)
  }
}

function batchResultText(result: { processed: number, skipped: number }) {
  return `处理 ${result.processed} 条${result.skipped ? `，跳过 ${result.skipped} 条` : ''}`
}

async function handleBatchArchive() {
  const count = selectedIds.value.length
  if (!count) return

  try {
    await ElMessageBox.confirm(
      `确定批量下架选中的 ${count} 条内容吗？下架后社区不再展示。`,
      '批量下架',
      { type: 'warning', confirmButtonText: '下架', cancelButtonText: '取消' }
    )
  } catch {
    return
  }

  const result = await batchNotes(selectedIds.value, 'archive')
  ElMessage.success(`已下架：${batchResultText(result)}`)
  // 批量处理完清空勾选，避免对已变更的数据继续操作
  tableRef.value?.clearSelection()
  loadList()
}

async function handleBatchDelete() {
  const count = selectedIds.value.length
  if (!count) return

  try {
    await ElMessageBox.confirm(
      `确定批量删除选中的 ${count} 条内容吗？删除后不可恢复。`,
      '批量删除',
      { type: 'warning', confirmButtonText: '删除', cancelButtonText: '取消' }
    )
  } catch {
    return
  }

  const result = await batchNotes(selectedIds.value, 'delete')
  ElMessage.success(`已删除：${batchResultText(result)}`)
  tableRef.value?.clearSelection()
  loadList()
}

function openBatchChannel() {
  batchChannelDialog.channel = ''
  batchChannelDialog.visible = true
}

async function submitBatchChannel() {
  const channel = batchChannelDialog.channel.trim()
  if (!channel) {
    ElMessage.warning('请选择或输入频道')
    return
  }

  batchChannelDialog.submitting = true
  try {
    const result = await batchNotes(selectedIds.value, 'channel', channel)
    ElMessage.success(`已改频道：${batchResultText(result)}`)
    batchChannelDialog.visible = false
    tableRef.value?.clearSelection()
    loadList()
  } finally {
    batchChannelDialog.submitting = false
  }
}

function resetForm() {
  window.clearTimeout(autosaveTimer)
  formRef.value?.resetFields()
  form.id = 0
  form.title = ''
  form.cover_url = ''
  form.cover_ratio = 1
  form.author_name = ''
  form.avatar_color = '#ff6b6b'
  form.channel = ''
  form.sort = 0
  form.content = ''
  form.status = 'draft'
  form.scheduled_at = ''
  form.tags = []
  form.sections = [createSection()]
  genPrompt.value = ''
  genSize.value = COVER_SIZES[0]
  // 关闭后复位编辑器状态，避免下一次打开误判为未保存
  editorReady.value = false
  baselineSnapshot.value = ''
  draftRestored.value = false
  autosaveAt.value = ''
  dragIndex.value = null
  dragOverIndex.value = null
}

async function openCreate() {
  isCreate.value = true
  originalStatus.value = 'draft'
  resetForm()
  // 新建一律草稿，后端也会强制覆盖
  form.status = 'draft'
  dialogVisible.value = true
  await restoreLocalDraft()
  markBaseline()
}

function toSectionForm(section: NoteSection): SectionForm {
  return {
    key: createSectionKey(),
    collapsed: false,
    title: section.title ?? '',
    content: section.content ?? '',
    type: section.type && section.type !== 'none' ? section.type : 'none',
    origin: {
      name: section.origin?.name ?? '',
      lng: section.origin?.lng,
      lat: section.origin?.lat
    },
    destination: {
      name: section.destination?.name ?? '',
      lng: section.destination?.lng,
      lat: section.destination?.lat
    },
    duration: section.duration ? Math.round(section.duration / 60) : undefined,
    completed: Boolean(section.completed),
    images: [...(section.images ?? [])]
  }
}

async function openEdit(row: AdminNote) {
  isCreate.value = false
  originalStatus.value = row.status
  resetForm()
  form.id = row.id
  form.title = row.title
  form.cover_url = row.cover_url
  form.cover_ratio = row.cover_ratio
  form.author_name = row.author_name
  form.avatar_color = row.avatar_color
  form.channel = row.channel
  form.sort = row.sort
  form.content = row.content ?? ''
  form.status = row.status ?? 'draft'
  form.scheduled_at = row.scheduled_at ?? ''
  form.tags = [...(row.tags ?? [])]
  form.sections = (row.sections ?? []).map(toSectionForm)
  if (!form.sections.length) {
    form.sections = [createSection()]
  }

  dialogVisible.value = true
  await restoreLocalDraft()
  markBaseline()

  if (uploadedImages.value.length && !uploadedImages.value.some((item) => item.url === form.cover_url)) {
    await selectCover(uploadedImages.value[0]!.url)
  }
}

function generateCover() {
  if (!genPrompt.value.trim()) {
    ElMessage.warning('请先输入提示词')
    return
  }
  form.cover_url = `${IMAGE_API_BASE}?prompt=${encodeURIComponent(genPrompt.value.trim())}&image_size=${genSize.value}`
  form.cover_ratio = SIZE_RATIOS[genSize.value] ?? 1
  ElMessage.success('已生成封面地址')
}

function loadImageRatio(url: string): Promise<number | null> {
  return new Promise((resolve) => {
    const image = new Image()
    image.onload = () => resolve(image.naturalWidth / image.naturalHeight || null)
    image.onerror = () => resolve(null)
    image.src = url
  })
}

async function selectCover(url: string) {
  form.cover_url = url
  const ratio = await loadImageRatio(url)
  if (ratio) {
    form.cover_ratio = Number(ratio.toFixed(4))
  }
}

function beforeUpload(section: SectionForm) {
  return async (file: File) => {
    if (file.size > 30 * 1024 * 1024) {
      ElMessage.warning('原图不能超过 30MB，请先压缩或裁剪')
      return false
    }
    uploadingCount.value += 1
    try {
      const compressed = await compressImage(file)
      const { url } = await uploadNoteImage(compressed)
      section.images.push(url)
      if (!form.cover_url || !uploadedImages.value.some((item) => item.url === form.cover_url)) {
        await selectCover(url)
      }
      ElMessage.success(compressed.size < file.size ? '图片已压缩并上传' : '图片上传成功')
    } catch {
      // 错误已统一处理
    } finally {
      uploadingCount.value -= 1
    }
    return false
  }
}

/** 封面图被移除后，顺延到第一张已上传图片 */
function resetCover() {
  const next = uploadedImages.value[0]?.url ?? ''
  form.cover_url = next
  if (next) {
    selectCover(next)
  }
}

function removeImage(section: SectionForm, index: number) {
  const [removed] = section.images.splice(index, 1)
  if (removed && form.cover_url === removed) {
    resetCover()
  }
}

function moveImage(section: SectionForm, index: number, delta: number) {
  const target = index + delta
  if (target < 0 || target >= section.images.length) return
  const [url] = section.images.splice(index, 1)
  if (url) section.images.splice(target, 0, url)
}

function addSection() {
  form.sections.push(createSection())
}
function removeSection(index: number) {
  const [removed] = form.sections.splice(index, 1)
  if (removed && removed.images.includes(form.cover_url)) {
    resetCover()
  }
}
function moveSection(index: number, delta: number) {
  const target = index + delta
  if (target < 0 || target >= form.sections.length) return
  const [section] = form.sections.splice(index, 1)
  if (section) form.sections.splice(target, 0, section)
}

function hasCoordinate(point: NoteSectionPoint) {
  return typeof point.lng === 'number' && Number.isFinite(point.lng) && typeof point.lat === 'number' && Number.isFinite(point.lat)
}

function buildPayload(): NotePayload {
  const sections = form.sections
    .map((section): NoteSection => {
      const images = section.images.filter(Boolean)
      const title = section.title.trim()
      const hasContent = Boolean(section.content.trim())
      const tripValid = section.type !== 'none' && hasCoordinate(section.origin) && hasCoordinate(section.destination)
      const base: NoteSection = {
        title: title || undefined,
        content: hasContent ? section.content : undefined,
        images: images.length ? images : undefined
      }
      if (!tripValid) return { ...base, type: 'none' }
      return {
        ...base,
        type: section.type,
        origin: { lng: section.origin.lng!, lat: section.origin.lat!, name: section.origin.name?.trim() || undefined },
        destination: { lng: section.destination.lng!, lat: section.destination.lat!, name: section.destination.name?.trim() || undefined },
        duration: section.duration ? Math.round(section.duration * 60) : undefined,
        completed: section.completed
      }
    })
    .filter((section) => Boolean(section.title || section.content || section.images?.length || section.type !== 'none'))

  return {
    title: form.title.trim(),
    cover_url: form.cover_url.trim(),
    cover_ratio: form.cover_ratio,
    avatar_color: form.avatar_color,
    channel: form.channel.trim(),
    sort: form.sort,
    content: form.content,
    // 只有审核视角能指定状态；后端也会再校验一次
    status: hasReviewPrivilege.value ? form.status : undefined,
    scheduled_at: hasReviewPrivilege.value && form.status === 'scheduled' ? form.scheduled_at : null,
    tags: form.tags,
    sections
  }
}

/** 排期选择器：只允许今天及以后，具体时间在提交时再校验 */
function disablePastDate(date: Date) {
  const today = new Date()
  today.setHours(0, 0, 0, 0)
  return date.getTime() < today.getTime()
}

async function handleSubmitForm(options: { asDraft?: boolean } = {}) {
  if (!formRef.value) return
  // 行程选了交通方式却没选点时，先定位到对应分段，避免用户满屏找错
  for (const [index, section] of form.sections.entries()) {
    if (section.type !== 'none' && (!hasCoordinate(section.origin) || !hasCoordinate(section.destination))) {
      ElMessage.warning(`第 ${index + 1} 段行程请选择完整的起点和终点`)
      focusSection(index)
      return
    }
  }

  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) {
    ElMessage.warning('还有必填项未填写完整，已定位到第一个错误项')
    return
  }

  if (hasReviewPrivilege.value && form.status === 'scheduled') {
    if (!form.scheduled_at) {
      ElMessage.warning('请选择定时发布时间')
      formRef.value.scrollToField('scheduled_at')
      return
    }
    if (new Date(form.scheduled_at).getTime() <= Date.now()) {
      ElMessage.warning('定时发布时间必须晚于当前时间')
      formRef.value.scrollToField('scheduled_at')
      return
    }
  }

  submitting.value = true
  try {
    const payload = buildPayload()
    if (options.asDraft) payload.save_as_draft = true

    if (isCreate.value) {
      await createNote(payload)
      ElMessage.success('新增成功')
    } else {
      const updated = await updateNote(form.id, payload)
      if (options.asDraft) {
        ElMessage.success('已保存为草稿，文章已从 app 下线，改完可再提交审核')
      } else if (originalStatus.value === 'published' && updated.status === 'pending') {
        ElMessage.success('内容已修改，已自动提交审核，请到审核管理通过后发布')
      } else {
        ElMessage.success('保存成功')
      }
    }
    // 服务端已经落库，本地暂存可以清掉
    clearLocalDraft()
    editorReady.value = false
    dialogVisible.value = false
    loadList()
  } catch {
    // 错误已统一处理
  } finally {
    submitting.value = false
  }
}

async function handleDelete(row: AdminNote) {
  if (!canDelete(row)) {
    ElMessage.warning(row.status === 'archived' ? '已下架的内容需要审核视角才能删除' : '当前状态下不可删除')
    return
  }
  try {
    await ElMessageBox.confirm(`确定删除内容「${row.title}」吗？`, '提示', { type: 'warning' })
  } catch {
    return
  }
  await deleteNote(row.id)
  ElMessage.success('删除成功')
  loadList()
}

async function handleSubmit(row: AdminNote) {
  try {
    await ElMessageBox.confirm(
      `确定提交内容「${row.title}」进入审核吗？审核通过后才会在社区上线。`,
      '提交审核',
      { type: 'info' }
    )
  } catch {
    return
  }
  await submitNote(row.id)
  ElMessage.success('已提交审核')
  loadList()
}

async function handleWithdraw(row: AdminNote) {
  try {
    await ElMessageBox.confirm(
      `确定撤回内容「${row.title}」吗？撤回后回到草稿状态，可以继续编辑。`,
      '撤回',
      { type: 'warning' }
    )
  } catch {
    return
  }
  await withdrawNote(row.id)
  ElMessage.success('已撤回')
  loadList()
}

/** 查看内容详情：列表接口已返回正文与分段，直接复用当前行数据 */
function openDetail(row: AdminNote) {
  detailNote.value = row
  detailVisible.value = true
}

async function openReviewHistory(row: AdminNote) {
  reviewDialog.visible = true
  reviewDialog.loading = true
  reviewDialog.title = `${row.title} · 审核历史`
  try {
    const result = await fetchNoteReviews(row.id)
    reviewDialog.items = result.items
  } catch {
    reviewDialog.items = []
  } finally {
    reviewDialog.loading = false
  }
}

// 标签下拉
async function loadTags() {
  if (!userStore.hasPermission('content:tag:list')) return
  const result = await fetchTags({ page: 1, per_page: 100 })
  tagOptions.value = result.items
}

async function handleFlagCommand(row: AdminNote, command: string) {
  const flag = command as 'pinned' | 'recommended' | 'featured'
  if (!['pinned', 'recommended', 'featured'].includes(flag)) return

  const payload = { [flag]: !row[flag] } as Partial<Pick<AdminNote, 'pinned' | 'recommended' | 'featured'>>
  const updated = await updateNoteFlags(row.id, payload)
  Object.assign(row, updated)
  ElMessage.success('运营标记已更新')
}

onMounted(() => {
  // 先按地址栏还原筛选，再加载
  restoreFromRoute()
  loadList()
  loadTags()
  window.addEventListener('beforeunload', handleBeforeUnload)
})

// 全局搜索跳转或浏览器前进后退时，按新的地址栏参数重新加载
watch(
  () => route.query,
  () => {
    if (route.path !== '/content/note') return
    if (matchesRouteQuery(route.query, buildRouteQuery())) return
    restoreFromRoute()
    loadList()
  }
)

onBeforeUnmount(() => {
  window.clearTimeout(autosaveTimer)
  window.removeEventListener('beforeunload', handleBeforeUnload)
})
</script>

<style scoped>
.page-hint {
  margin-right: 8px;
  padding: 4px 12px;
  font-size: 12px;
  color: var(--el-color-primary-dark-2);
  background: var(--el-color-primary-light-9);
  border-radius: 999px;
  border: 1px solid var(--el-color-primary-light-8);
}

/* 操作列「更多」：和前面的文字按钮保持同样的间距 */
.more-trigger {
  margin-left: 12px;
}

.more-arrow {
  margin-left: 2px;
  font-size: 12px;
}

.batch-bar {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-bottom: 12px;
  padding: 8px 12px;
  border-radius: 10px;
  background: var(--el-fill-color-light);
}

.batch-hint {
  margin-right: 4px;
  color: var(--el-text-color-secondary);
  font-size: 12px;
}

.flag-cell {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 4px;
}

.flag-trigger {
  padding: 0;
  font-size: 12px;
}

.cover-thumb {
  width: 52px;
  height: 52px;
  border-radius: 10px;
  display: block;
  object-fit: cover;
  border: 1px solid var(--c-line);
  background: var(--c-surface);
  transition: transform 0.2s ease;
}
.cover-thumb:hover {
  transform: scale(1.05);
}

.muted {
  color: var(--c-ink-3);
  font-size: 12px;
}
.gen-row {
  display: flex;
  gap: 8px;
  width: 100%;
}
.hint {
  margin-left: 10px;
  color: var(--el-text-color-secondary);
  font-size: 12px;
}
.hint.block {
  display: block;
  margin-left: 0;
  margin-top: 8px;
}
.author-text {
  color: var(--el-text-color-primary);
}
.section-tip {
  margin: -6px 0 12px;
  color: var(--el-text-color-secondary);
  font-size: 12px;
}
.section-card {
  margin-bottom: 12px;
  padding: 0;
  overflow: hidden;
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 10px;
  background: var(--el-fill-color-blank);
  transition: border-color 0.2s ease, box-shadow 0.2s ease;
}
.section-card:hover {
  border-color: var(--el-color-primary-light-5);
}
.section-card.is-dragover {
  border-color: var(--el-color-primary);
  box-shadow: 0 0 0 2px var(--el-color-primary-light-8);
}
.section-head {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 12px;
  background: var(--el-fill-color-light);
  border-bottom: 1px solid var(--el-border-color-lighter);
}
.section-card.is-collapsed .section-head {
  border-bottom: none;
}
.section-drag {
  display: inline-flex;
  align-items: center;
  color: var(--el-text-color-secondary);
  cursor: grab;
}
.section-drag:active {
  cursor: grabbing;
}
.section-title {
  font-weight: 600;
  color: var(--el-text-color-primary);
  white-space: nowrap;
}
.section-summary {
  margin-right: auto;
  overflow: hidden;
  font-size: 12px;
  color: var(--el-text-color-secondary);
  text-overflow: ellipsis;
  white-space: nowrap;
}
.section-actions {
  display: flex;
  align-items: center;
  gap: 2px;
}
.section-actions :deep(.el-button) {
  font-size: 12px;
}
.section-body {
  padding: 14px 14px 2px;
}
.section-check {
  margin-left: 12px;
}
.upload-block {
  width: 100%;
}
.upload-actions {
  display: flex;
  align-items: center;
  gap: 10px;
}
.add-section {
  width: 100%;
  margin-bottom: 8px;
  border-style: dashed;
}
.thumb-grid,
.cover-picker {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin-top: 10px;
}
.thumb {
  position: relative;
  width: 96px;
  height: 96px;
  overflow: hidden;
  border-radius: 8px;
  border: 1px solid var(--el-border-color-lighter);
  background: var(--el-fill-color-light);
}
.thumb img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
}
.thumb__badge {
  position: absolute;
  top: 4px;
  left: 4px;
  padding: 1px 6px;
  border-radius: 999px;
  background: var(--el-color-primary);
  color: #fff;
  font-size: 10px;
}
.thumb__bar {
  position: absolute;
  right: 0;
  bottom: 0;
  left: 0;
  display: flex;
  justify-content: space-around;
  padding: 2px 0;
  background: rgba(0, 0, 0, 0.55);
  opacity: 0;
  transition: opacity 0.2s ease;
}
.thumb:hover .thumb__bar {
  opacity: 1;
}
.thumb__bar button {
  display: inline-flex;
  align-items: center;
  padding: 0 3px;
  border: none;
  background: transparent;
  color: #fff;
  font-size: 12px;
  cursor: pointer;
}
.thumb__bar button:disabled {
  color: rgba(255, 255, 255, 0.4);
  cursor: not-allowed;
}
.cover-option {
  position: relative;
  width: 100px;
  height: 100px;
  overflow: hidden;
  border-radius: 8px;
  border: 2px solid transparent;
  cursor: pointer;
}
.cover-option.is-active {
  border-color: var(--el-color-primary);
}
.cover-option img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
}
.cover-option__tag {
  position: absolute;
  right: 0;
  bottom: 0;
  left: 0;
  padding: 2px 0;
  background: rgba(0, 0, 0, 0.55);
  color: #fff;
  font-size: 11px;
  text-align: center;
}

/* 审核时间线 */
.review-timeline-main {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 4px;
}
.review-status-change {
  font-size: 13px;
  color: var(--el-text-color-regular);
  display: inline-flex;
  align-items: center;
  gap: 4px;
}
.change-arrow {
  font-size: 13px;
  color: var(--el-text-color-secondary);
}
.review-timeline-sub {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}
.review-timeline-sub .reviewer {
  margin-right: 8px;
}
.review-timeline-sub .reason {
  color: var(--el-color-danger);
}

/* ---------- 全屏编辑抽屉 ---------- */
.editor {
  display: flex;
  flex-direction: column;
  height: 100%;
  background: var(--el-bg-color-page);
}

.editor__head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 12px 24px;
  background: var(--el-bg-color);
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.editor__title {
  display: flex;
  align-items: center;
  gap: 8px;
}

.editor__name {
  font-size: 16px;
  font-weight: 600;
}

.editor__head-right {
  display: flex;
  align-items: center;
  gap: 12px;
}

.editor__autosave {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.editor__body {
  display: flex;
  flex: 1;
  min-height: 0;
}

.editor__main {
  flex: 1;
  min-width: 0;
  overflow-y: auto;
  padding: 20px 24px 32px;
}

.editor__preview {
  display: flex;
  flex-direction: column;
  flex-shrink: 0;
  width: 380px;
  background: var(--el-bg-color);
  border-left: 1px solid var(--el-border-color-lighter);
}

.editor__foot {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 12px 24px;
  background: var(--el-bg-color);
  border-top: 1px solid var(--el-border-color-lighter);
}

.editor__foot-hint {
  margin-right: auto;
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

/* 表单分组卡片 */
.form-group {
  max-width: 880px;
  margin-bottom: 18px;
  padding: 16px 20px 4px;
  background: var(--el-bg-color);
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 12px;
}

.form-group__head {
  display: flex;
  align-items: baseline;
  gap: 10px;
  margin-bottom: 16px;
  padding-bottom: 10px;
  border-bottom: 1px dashed var(--el-border-color-lighter);
}

.form-group__title {
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.form-group__hint {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.form-subtitle {
  margin: 6px 0 10px;
  font-size: 13px;
  font-weight: 600;
  color: var(--el-text-color-regular);
}

/* 右侧预览 */
.preview-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  padding: 14px 20px;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.preview-head__title {
  font-size: 14px;
  font-weight: 600;
}

.preview-head__hint {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.preview-scroll {
  flex: 1;
  overflow-y: auto;
  padding: 16px 20px 24px;
}

.preview-card {
  overflow: hidden;
  border-radius: 14px;
  background: var(--el-fill-color-lighter);
  box-shadow: 0 2px 10px rgba(0, 0, 0, 0.06);
}

.preview-cover {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  max-height: 320px;
  background: var(--el-fill-color-dark);
}

.preview-cover img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.preview-cover__empty {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.preview-card__body {
  padding: 12px 14px 14px;
}

.preview-card__title {
  margin: 0 0 10px;
  font-size: 15px;
  font-weight: 600;
  line-height: 1.4;
}

.preview-card__meta {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.preview-avatar {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 22px;
  height: 22px;
  border-radius: 50%;
  color: #fff;
  font-size: 11px;
}

.preview-channel {
  margin-left: auto;
  padding: 1px 8px;
  border-radius: 999px;
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary-dark-2);
}

.preview-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin-top: 10px;
}

.preview-tag {
  font-size: 12px;
  color: var(--el-color-primary);
}

.preview-detail {
  margin-top: 18px;
}

.preview-detail__title {
  margin: 0 0 8px;
  font-size: 13px;
  font-weight: 600;
}

.preview-detail__intro {
  margin: 0 0 12px;
  padding: 10px 12px;
  border-radius: 10px;
  background: var(--el-fill-color-light);
  font-size: 12px;
  line-height: 1.6;
  color: var(--el-text-color-regular);
}

.preview-section {
  margin-bottom: 12px;
  padding-left: 10px;
  border-left: 2px solid var(--el-border-color);
}

.preview-section__title {
  margin: 0 0 4px;
  font-size: 13px;
  font-weight: 600;
}

.preview-section__meta {
  margin: 0;
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.preview-section__text {
  margin: 4px 0 0;
  font-size: 12px;
  line-height: 1.6;
  color: var(--el-text-color-regular);
}

.preview-empty {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.preview-tips {
  margin-top: 20px;
  font-size: 12px;
  line-height: 1.8;
  color: var(--el-text-color-secondary);
}

.preview-tips p {
  margin: 0;
}

@media (max-width: 1440px) {
  .editor__preview {
    width: 330px;
  }
}

@media (max-width: 1180px) {
  .editor__preview {
    display: none;
  }
}

/* 移动端：单列编辑，标签堆叠到控件上方 */
@media (max-width: 768px) {
  .editor__head {
    gap: 8px;
    padding: 10px 12px;
  }

  .editor__head-right {
    gap: 4px;
  }

  .editor__autosave {
    display: none;
  }

  .editor__main {
    padding: 12px 12px 24px;
  }

  .form-group {
    margin-bottom: 12px;
    padding: 12px 12px 2px;
  }

  .form-group__head {
    flex-direction: column;
    align-items: flex-start;
    gap: 4px;
    margin-bottom: 12px;
  }

  .editor__foot {
    flex-wrap: wrap;
    padding: 10px 12px;
  }

  .editor__foot-hint {
    display: none;
  }

  .editor :deep(.el-form-item) {
    display: block;
  }

  .editor :deep(.el-form-item__label) {
    width: auto !important;
    justify-content: flex-start;
    padding-bottom: 4px;
  }

  .editor :deep(.el-form-item__content) {
    margin-left: 0 !important;
  }

  /* 封面选择改为两列网格，避免一行只放一个 */
  .cover-picker {
    display: grid;
    grid-template-columns: repeat(2, 1fr);
  }

  .cover-option {
    width: 100%;
    height: 88px;
  }

  .gen-row {
    flex-wrap: wrap;
  }

  .gen-row .el-select {
    width: 100% !important;
  }
}
</style>

<style>
/* 全屏抽屉：去掉 Element 默认内边距，交给内部列自行滚动 */
.editor-drawer .el-drawer__body {
  padding: 0;
  overflow: hidden;
}
</style>
