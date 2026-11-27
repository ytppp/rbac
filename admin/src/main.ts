import { createApp } from 'vue'
import { createPinia } from 'pinia'
import * as ElementPlusIconsVue from '@element-plus/icons-vue'
// 指令不走模板编译的自动引入，需显式注册 v-loading
import { vLoading } from 'element-plus/es/components/loading/index'

// Element Plus 改为按需引入：模板中的组件由 unplugin-vue-components 自动注入。
// 函数式调用的组件（ElMessage / ElMessageBox / ElNotification / Loading 指令）
// 不走模板编译，需要在这里手动补上样式。
import 'element-plus/es/components/message/style/css'
import 'element-plus/es/components/message-box/style/css'
import 'element-plus/es/components/notification/style/css'
import 'element-plus/es/components/loading/style/css'

import '@/styles/index.css'

import App from './App.vue'
import router from './router'
import { setupDirectives } from '@/directives/permission'

const app = createApp(App)

app.use(createPinia())
app.use(router)

// 全局注册 Element Plus 图标，便于权限表里用 icon 名称直接渲染菜单图标
Object.entries(ElementPlusIconsVue).forEach(([name, component]) => {
  app.component(name, component)
})

setupDirectives(app)
app.directive('loading', vLoading)

app.mount('#app')
