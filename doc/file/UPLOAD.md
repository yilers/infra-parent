# 文件上传与断点续传

[返回文件服务](README.md) · [接口参数及签名](API.md)

## 模式

| 窗口选项 | 模式 | 文件字节经过的路径 | 持久化任务 |
|---|---|---|---|
| 自动选择 | AUTO | 按配置和大小决策 | 取决于最终方式 |
| 后端普通上传 | SERVER | 浏览器 → 服务端 → 存储 | 无 |
| 后端分片上传 | SERVER_MULTIPART | 浏览器逐片 → 服务端 → 存储 | 有 |
| 预签名直传 | DIRECT | 浏览器 PUT → 对象存储 | 有 |
| 预签名分片上传 | DIRECT_MULTIPART | 浏览器逐片 PUT → 对象存储 | 有 |

配置通道为 SERVER、DIRECT 或 BOTH。本地平台只允许 SERVER。AUTO 在允许直传的 S3 平台优先直传，其他情况走后端。达到 50 MiB 自动分片，低于该值使用普通方式。手动直传单文件上限 5 GiB。后端接收 multipart 还受网关和 Spring 限制，当前启动器单文件和请求上限均为 100 MB，表单会占额外空间，接近上限请使用分片。

## 前端组件

前端仓库 `apps/infra-web/src/components/file-upload/index.vue`。布局中挂载一次 `panel.vue`，页面切换不会取消任务。登录令牌变化、退出或布局卸载时清空本地队列。上传组件返回逻辑文件 ID 数组，单个文件可监听 success 取到包含 id、fileName、mode 的结果。

```vue
<script setup lang="ts">
import { ref } from 'vue';
import FileUpload from '#/components/file-upload/index.vue';

const fileIds = ref<string[]>([]);
</script>

<template>
  <FileUpload v-model="fileIds" config-code="docs" :max-count="5"
              mode="SERVER_MULTIPART" accept=".pdf,.zip,.txt" />
</template>
```

不指定 mode 时可操作模式选择器。指定配置或模式时对应选项锁定。accept 和 maxCount 用于界面约束，后端独立检查文件大小、扩展名、调用者、配置授权和实际上传模式。扩展名限制不能代替内容检测。

文件选择使用 Ant Design Vue，上传使用 Uppy Core 和 XHR Upload，Worker 通过 hash-wasm 每次读取 4 MiB 计算 SHA-256。浏览器不持有平台永久密钥。文件选择、任务控制和签名适配在前端完成，无需另起 Companion 或 tus 服务。

## 协议流程

```mermaid
sequenceDiagram
    participant B as 浏览器
    participant F as 文件服务
    participant S as 存储平台
    B->>F: POST /file/upload/init
    F-->>B: 实际模式、已完成文件或任务及已上传分片
    alt 秒传命中
        B->>B: 保存返回的 file.id
    else 普通后端上传
        B->>F: POST /file/upload (file, configCode)
        F->>S: 流式写入
        F-->>B: 文件信息
    else 预签名或分片
        loop 仅处理缺失的分片，普通直传执行一次
            alt 预签名
                B->>F: POST /file/upload/presign
                F-->>B: URL、请求头、过期时间
                B->>S: PUT 原始 Blob
            else 后端分片
                B->>F: POST /file/upload/part
                F->>S: 写入分片
            end
        end
        B->>F: POST /file/upload/complete
        F->>S: 核验分片、合并或复制、读取内容校验
        F-->>B: 文件信息
    end
```

- 秒传仅复用同租户、同配置、同用户或同凭证本人已经拥有、大小和摘要相同的有效文件，返回新的逻辑 ID。勾选跳过秒传只关闭本次复用，已有分片任务仍然可以恢复。
- 分片从 1 开始。默认 10 MiB，范围 5 至 64 MiB，最多 10000 片。服务端同时校验存储平台声明的单片大小、分片数量及文件大小上限，按更严格的限制规划。以 init 返回的 partSize 为准。1 GiB 按 10 MiB 分成 103 片，最后一片为 4 MiB。若 uploaded 为 [1,3]，下一次应补第 2 片和第 4 片起的缺口。
- 同时最多处理两个文件，每文件默认四片并发，窗口范围 1 至 6。失败的单片最多重试三次，等待 1、2、4 秒。预签名重试重新申请地址。后端中转按任务锁串行持久化分片，直传可直接并行写入存储。
- 暂停终止当前请求并保留任务，取消会调用 abort。刷新后需要重新选择文件，浏览器不会自动重新打开本地路径。用户任务按配置、文件名、摘要、大小、实际模式恢复，外部凭证需复用 requestId。过期或取消后需重新开始并使用新请求号。
- 服务端在恢复和提交时读取存储平台的实际分片列表，浏览器无需回传 ETag。直传的分片记录在恢复或 progress 对账时更新，不能用数据库当前分片条数计算实时进度。
- 完成阶段会校验分片连续性、长度和整文件摘要。预签名上传节省浏览器到业务服务的上行流量，当前实现仍会从存储端流式回读校验，普通 PUT 还会复制对象。大文件要为完成接口留足代理超时和内网带宽。确认请求超时后优先用原任务 ID 重试 complete。
