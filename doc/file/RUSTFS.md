# RustFS 与 S3 兼容平台

[文件服务](README.md) · [上传流程](UPLOAD.md)

## 部署与配置

1. 准备 RustFS 实例。开发机上应用使用 9000 时，可以将对象 API 映射到 9100，控制台映射到 9101。签名和 SDK 请求均使用对象 API。创建私有桶，例如 `infra-files`，为服务账号授予所需的桶访问、列举分片、读写、复制、合并、取消及删除权限。
2. 独立生成 32 字节随机密钥并 Base64 编码，例如在安全终端运行 `openssl rand -base64 32`。把结果放在部署密钥管理中，通过 `FILE_SECRET_KEY` 注入，所有实例保持一致。密钥用于加密数据库中的平台 Secret，不能直接替换，否则旧记录无法解密。仅使用本地存储可省略。
3. 设置 `file.allowed-endpoints`，逗号分隔，必须与页面填写的端点完全一致。此项只允许可信存储服务，不应把用户提供的任意地址加入白名单。Compose 对应变量为 `FILE_ALLOWED_ENDPOINTS`。
4. 新建平台，存储类型选择 RustFS / S3，保存后测试连接。连接测试检查服务端 HeadBucket，浏览器跨域要单独验证。

本机 Spring Boot 配置示例，浏览器和应用必须都能访问该地址。

```properties
file.allowed-endpoints=http://127.0.0.1:9100
file.root=./data/files
```

Docker Compose 外部配置示例，RustFS 和应用容器需要位于可互相解析的网络中。

```dotenv
FILE_ALLOWED_ENDPOINTS=http://rustfs:9000,https://files.example.com
```

| 平台字段 | 本机 | Docker 示例 |
|---|---|---|
| 服务端地址 | http://127.0.0.1:9100 | http://rustfs:9000 |
| 签名地址 | 同址可留空 | https://files.example.com |
| 区域 | us-east-1 | 使用实际桶区域 |
| 存储桶 | infra-files | infra-files |
| 访问标识、密钥 | 服务账号 | 服务账号 |

端点不带路径、桶名、查询串或末尾斜杠。适配器使用 AWS SDK v2、路径式寻址和 WHEN_REQUIRED 校验策略。编辑平台时可以更新密钥，留空沿用原密文。要使用另一存储桶请新建平台。配置上限不能替代网关或存储方的请求体限制。

## 浏览器直传

- 浏览器必须能访问签名端点。HTTPS 页面使用 HTTPS 对象地址，反向代理保留签名使用的 Host、路径和查询参数，避免重复编码。不要在签名后改域名。
- 桶 CORS 允许实际前端 Origin、PUT 和所需的 GET、HEAD，允许签名头及 Content-Type，暴露 ETag。代理需要让预检请求到达正确的跨域处理层。示例按实际平台管理工具转换。
- 存储只允许应用服务器 IP 时，浏览器直传会失败。选后端上传，或提供只开放必要对象操作的受控签名入口。不要给浏览器长期凭证。
- 一次 PUT 的签名地址在到期前可能重复使用。文件服务通过暂存键隔离正式对象，但不能阻止未过期地址产生额外带宽或临时空间消耗。请配置桶配额、上传请求大小和过期策略，不在日志中记录签名查询串。

```json
[{
  "AllowedOrigins": ["https://app.example.com"],
  "AllowedMethods": ["PUT", "GET", "HEAD"],
  "AllowedHeaders": ["Content-Type", "x-amz-*"],
  "ExposeHeaders": ["ETag"],
  "MaxAgeSeconds": 600
}]
```

| 现象 | 先检查 |
|---|---|
| 连接测试失败 | 容器 DNS、端口、白名单、密钥、桶名称及 HeadBucket 权限 |
| 预检失败 | 浏览器 Origin、请求头、代理 OPTIONS、桶 CORS |
| 签名不匹配 | 时钟、签名端点、Host、路径和浏览器实际发送的头 |
| 413 | 反向代理、容器 multipart 上限，降低分片大小 |
| 完成阶段失败 | 分片是否齐全，是否有读、复制及合并权限，文件摘要和代理超时 |

## 预览和公开访问

默认选择私有，复制链接时可选 15 分钟、1 小时、12 小时或 1 天。对象 API 需要支持签名 GET 和单段 Range。代理应保留 Host、路径、查询参数及 Range，浏览器需能访问签名端点。

仅在专用公开桶已配置匿名读取时选择公开。文件服务只决定生成哪种地址，不修改桶策略。请勿开放匿名写入。公开链接使用签名端点（未填时使用服务端点）、桶名和对象键，无到期时间。切回私有时还需在存储侧取消匿名读取。不要在浏览器无法访问的 Docker 内网地址上生成对外链接。
