# UPM SSO 业务前端接入

选好 [客户端 JAR](SSO_CLIENT.md) 或 [手工实现后端](SSO_CLIENT_MANUAL.md)，再接入业务前端。两种方式走同一个顺序：

1. 业务登录页获取公开 SSO 配置，生成随机 `state`，存在当前标签页的 `sessionStorage`。
2. 在同一标签页跳到 UPM 授权页。用户用账号密码或钉钉登录。已有有效 UPM 登录态时，UPM 直接给当前应用签发 ticket。
3. UPM 把浏览器跳回业务前端，回调地址携带 ticket 和 `state`。业务前端比对 `state`，清理地址栏，再向业务后端提交 ticket。
4. 业务后端换票后返回业务 token。前端保存 token，调用 `/sso/current` 初始化用户、菜单和按钮权限，然后进入业务首页。

**业务登录页和业务回调页必须同源、同标签页。** 同源指协议、主机、端口都一致。生产环境使用 HTTPS，本地可用 `http://127.0.0.1` 或 `http://localhost`，登录和回调始终选同一个。应用密钥留在业务后端。注销推送走 UPM 后端到业务后端的直连。

## 内嵌 HTML

适合业务后端直接提供 HTML 静态资源的项目，例如 jzy-platform。在业务后端的 `src/main/resources/static/` 放入这三个示例文件：

- [login.html](examples/sso/login.html) 实现「统一登录」按钮。已有登录页时，可以只迁入按钮和脚本调用。
- [sso-callback.html](examples/sso/sso-callback.html) 接收回调并写入业务 token。把文件里的 `/home.html` 改为业务首页路径，`/login.html` 改为失败后回退的登录路径。
- [sso-client.mjs](examples/sso/sso-client.mjs) 提供发起授权、结束登录和组装 token 请求头的函数。

例如业务站点是 `http://127.0.0.1:9004`，打开 `/login.html` 后，默认同源请求 `/sso/config` 和 `/sso/login`。UPM 应用「授权回调地址」与业务后端 `callback-url` 都填 `http://127.0.0.1:9004/sso-callback.html`，「注销推送地址」填 UPM 可达的同一业务后端 `/sso/pushC` 地址。业务登录页和回调 HTML 需要允许匿名访问。

首页用和回调一致的存储键读取 token，然后加载用户和菜单：

```js
import { tokenHeaders } from './sso-client.mjs';

const token = JSON.parse(localStorage.getItem('oa:sso-token') || 'null');
if (!token) {
  location.replace('/login.html');
} else {
  const response = await fetch('/sso/current', { headers: tokenHeaders(token) });
  const result = await response.json();
  if (response.status === 401 || result.code === 401) {
    localStorage.removeItem('oa:sso-token');
    location.replace('/login.html');
  } else if (response.ok && result.code === 200) {
    const { user, application, menus, permissions } = result.data;
    // 用业务页面已有的渲染方法初始化用户、租户和菜单。
  }
}
```

宿主如果用自定义业务状态码表示登录失效，按项目实际响应替换示例中的判断。

## 前后端分离

以 OA 前端 `https://oa.example.com`、OA 后端 `https://oa-api.example.com` 为例：

| 配置 | 值 |
| --- | --- |
| UPM 应用「授权回调地址」 | `https://oa.example.com/sso/callback` |
| 业务后端 `upm.sso.client.callback-url` | `https://oa.example.com/sso/callback` |
| UPM 应用「注销推送地址」 | `https://oa-api.example.com/sso/pushC` |
| 前端访问业务 API | 同源 `/api/sso/*`，代理到 OA 后端的 `/sso/*` |

### 登录按钮和 Vue 回调路由

把 [sso-client.mjs](examples/sso/sso-client.mjs) 放到业务前端的 `src/sso/`。在登录页按钮的点击事件里调用：

```js
import { startSso } from '@/sso/sso-client.mjs';

await startSso('/api');
```

如果前端使用 History 路由，注册 `/sso/callback`，并在登录守卫中允许匿名进入该路由。回调要在保存业务 token 之后再跳转受保护页面。下面以 Vue 为例，按自己的路由和认证仓库调整两个导入及存储调用。

```vue
<script setup>
import { onMounted, ref } from 'vue';
import { useRouter } from 'vue-router';
import { finishSso, tokenHeaders } from '@/sso/sso-client.mjs';
import { useAuthStore } from '@/stores/auth';

const router = useRouter();
const auth = useAuthStore();
const error = ref('');

onMounted(async () => {
  try {
    const token = await finishSso('/api');
    const response = await fetch('/api/sso/current', { headers: tokenHeaders(token) });
    const result = await response.json();
    if (!response.ok || result.code !== 200) {
      throw new Error(result.msg || '读取业务登录上下文失败');
    }
    // 项目自己实现：保存业务 token，加载用户、菜单和按钮权限。
    await auth.setSsoSession(token, result.data);
    await router.replace('/');
  } catch (failure) {
    error.value = failure.message;
  }
});
</script>

<template>
  <p role="status">{{ error || '正在登录…' }}</p>
  <RouterLink v-if="error" to="/login">重新登录</RouterLink>
</template>
```

若业务前端使用 Hash 路由，也可以把示例 `sso-callback.html` 放进前端项目的 `public/`，与 `sso-client.mjs` 一起发布。改为调用 `finishSso('/api')`，将 token 写入业务应用已有的存储，然后跳到 `/#/home` 等实际首页路由。UPM 白名单和业务端 `callback-url` 对应填写前端站点的 `/sso-callback.html`。

### 反向代理和跨域

History 路由部署时，直接访问 `/sso/callback` 也要返回业务前端的 `index.html`。以下 Nginx 片段放在业务前端站点配置的 `server` 内。保留 `proxy_pass` 末尾的斜杠，使 `/api/sso/login` 转发为 `/sso/login`。

```nginx
location /api/ {
    proxy_pass http://oa-backend:9004/;
}

location / {
    try_files $uri $uri/ /index.html;
}
```

如果前端直接请求另一个 origin 的业务 API，把 `startSso('/api')` 和 `finishSso('/api')` 的参数改成 `https://oa-api.example.com`。业务后端 CORS 允许该业务前端 origin、`GET`、`POST` 和预检，并放行 `Content-Type` 与配置的 token 请求头。授权回调仍然指向业务前端的域名。

## 手工后端的响应格式

现成 JAR 的 `/sso/config`、`/sso/login` 和 `/sso/current` 返回 Infra 的 `Result`，业务数据在 `data` 下。手工接入指南的 `/sso/config` 和 `/sso/login` 示例使用 `SaResult`，字段在 JSON 顶层。复用本页的辅助脚本时，可以把 `readResult` 的返回行改成 `return result.data ?? result;`。该手工示例的 `/sso/current` 直接返回上下文对象，业务前端应按自己的 Controller 实际结构读取。 [手工后端与前端示例](SSO_CLIENT_MANUAL.md#5-浏览器发起登录与回调)

## 退出和联调

- 用户主动退出时，带业务 token 请求 `POST /sso/logout`，随后清理前端的业务 token、菜单和用户状态，返回业务登录页。
- 用户在 UPM 或另一个应用退出后，业务前端可以在下次请求收到登录失效响应时清理本地状态。业务后端通过 `/sso/pushC` 处理 UPM 推送。
- 首次联调依次检查账号密码登录、钉钉登录、UPM 已登录时免输密码、`/sso/current` 的应用权限、业务接口权限校验和两边的退出联动。
- 回调刷新时已经消费的 ticket 无法继续使用，可以返回业务登录页重新发起。部署时建议避免在反向代理访问日志中记录含 ticket 的回调查询参数。
