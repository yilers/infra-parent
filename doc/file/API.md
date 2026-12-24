# 文件服务接口

[文件服务](README.md) · [上传步骤](UPLOAD.md) · [RustFS](RUSTFS.md)

## 接入方式

- 单体服务引入 `io.github.yilers:file-core` 并扫描 `io.github.yilers.file`。宿主提供 MyBatis-Plus 租户、分页和乐观锁插件，加载 classpath*:/mapper/*.xml，开启事务和调度。只使用 Java 服务可设置 `file.http.enabled=false`。依赖 `file-api` 只获得契约。
- 登录接口由 Sa-Token 校验菜单和按钮。独立宿主负责恢复可信的 `RequestContextHolder`，设置 tenantId 及 userId 或 credentialId 二者之一，并在请求结束时清理。Java 直接调用仍需业务层先完成操作授权。
- 外部服务在调用凭证中授权接口，再在「文件配置 → 授权凭证」中选择同租户的凭证。宿主提供 `ApiCredentialProvider`、Redis、签名过滤器和拦截器，并从验签后的 `ApiCallerContext` 恢复租户及凭证身份。不要把凭证 Secret 放在前端。
- 以下 JSON 示例为请求正文或成功响应中的 data。ID 按字符串处理避免 JS 精度丢失。外部接口均为 POST，禁止 URL 查询参数。管理端不对外部凭证开放。

## Java 普通上传

```java
import io.github.yilers.file.entity.FileInfo;
import io.github.yilers.file.model.Upload;
import io.github.yilers.file.service.FileUploadService;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

public class DocumentUploader {
    private final FileUploadService uploads;

    public DocumentUploader(FileUploadService uploads) {
        this.uploads = uploads;
    }

    public Long save(Path path) throws IOException {
        var meta = new Upload.Metadata("docs", path.getFileName().toString(), null, null, null);
        try (var stream = Files.newInputStream(path)) {
            FileInfo result = uploads.upload(meta, stream, Files.size(path));
            return result.getId();
        }
    }
}
```

普通后端上传可不调用 init。上述示例使用已有用户身份。文件与业务的绑定、跨用户分享和附件级权限由宿主决定，不能仅凭 fileId 读取他人文件。

## 登录及外部接口

下表以登录接口前缀 `/file` 为例。外部接口替换为 `/open-api/file`，例如 `POST /open-api/file/upload/init`。

| 路径 | 输入和结果 | 外部权限 |
|---|---|---|
| POST /upload/init | 上传意图 → 实际模式、任务、已完成分片或文件 | file:upload |
| POST /upload | multipart 普通文件 → 文件信息 | file:upload |
| POST /upload/part | multipart 单片 → 成功状态 | file:upload |
| POST /upload/presign | taskId、可选 numbers → 签名数组 | file:upload:presign |
| POST /upload/progress | taskId → 含 uploaded 的计划 | file:upload |
| POST /upload/complete | taskId → 文件信息，支持重复确认 | file:upload |
| POST /upload/abort | taskId → 取消任务 | file:upload |
| POST /findById | id → 当前主体可访问的文件 | file:query |
| POST /presign | id → S3 临时 GET 地址 | file:download:presign |
| POST /deleteById | id → 删除逻辑记录 | file:delete |
| GET /download/{id} | 登录下载。外部使用 POST /download，JSON 传 id。支持单段 Range | file:download |

初始化示例为 12 MiB 文件，摘要示意值必须替换成真实文件的 SHA-256 小写十六进制。

```json
{
  "configCode":"docs",
  "fileName":"report.zip",
  "size":12582912,
  "sha256":"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
  "mode":"DIRECT_MULTIPART",
  "partSize":10485760,
  "requestId":"report-20261223-001",
  "skipInstant":false
}
```

示例返回值如下。file 有值时直接保存其 id。SERVER 没有 taskId，使用普通上传接口发送原始文件。

```json
{"mode":"DIRECT_MULTIPART","taskId":"123456789","partSize":"10485760","uploaded":[],"file":null}
```

1. 分片签名传 `{"taskId":"123456789","numbers":[1,2]}`，每次最多 20 片。普通直传仅传 taskId。返回列表中每项含 partNumber、url、headers 和 expiresAt。
2. 使用返回的 URL 和 headers 发 PUT，正文为对应的原始字节。不要封装 FormData，不要附带应用令牌。签名过期则重新申请。
3. 登录用户后端分片使用 multipart 字段 taskId、partNumber、file。普通上传用 configCode、file。外部 multipart 使用下述两段协议。
4. progress、complete、abort 均传 `{"taskId":"123456789"}`。以 complete 成功返回的 id 为准。下载、签发临时链接、删除通常传 `{"id":"987654321"}`。
5. 外部系统每个文件使用独立 requestId，长度 1 至 64，限字母、数字、下划线、短横线。同一凭证重试复用原编号及相同内容，每次重签时间和 nonce。批量上传按文件独立请求，调用方控制并发和重试。

## 外部签名

JSON 接口保持 [v1 签名](../shortlink/README.md#外部系统调用)。普通文件和后端分片上传使用 v2。请求为 multipart/form-data，仅允许一个 meta 和一个 file。meta 是 UTF-8 原始 JSON 字节，普通上传如 `{"configCode":"docs","fileName":"a.pdf","requestId":"doc-001"}`，分片如 `{"taskId":"123456789","partNumber":1}`。file 为原始字节。原始文件名以签名内的 fileName 为准。

v2 仍传 X-Api-Key、X-Api-Timestamp、X-Api-Nonce、X-Api-Signature 四个请求头。参数沿用 v1 的 accessKey、method、pathHash、timestamp、nonce、bodyHash，version 为 2，bodyHash 为 meta 摘要，增加 fileHash 为文件或当前分片摘要。boundary、表单头不进入签名。使用 common-auth 的 Java 示例：

```java
String path = "/open-api/file/upload";
String time = Long.toString(System.currentTimeMillis());
String nonce = java.util.UUID.randomUUID().toString();
byte[] meta = """
        {"configCode":"docs","fileName":"a.pdf","requestId":"doc-001"}
        """.strip().getBytes(java.nio.charset.StandardCharsets.UTF_8);
String signature;
try (var stream = java.nio.file.Files.newInputStream(file)) {
    var fields = ApiSignProtocol.multipartParameters(accessKey, path, time, nonce, meta, stream);
    signature = ApiSignProtocol.template(secret).createSign(fields);
}
var body = new org.springframework.util.LinkedMultiValueMap<String, Object>();
body.add("meta", meta);
body.add("file", new org.springframework.core.io.FileSystemResource(file));
String response = org.springframework.web.client.RestClient.create(baseUrl)
    .post().uri(path)
    .header("X-Api-Key", accessKey)
    .header("X-Api-Timestamp", time)
    .header("X-Api-Nonce", nonce)
    .header("X-Api-Signature", signature)
    .contentType(org.springframework.http.MediaType.MULTIPART_FORM_DATA)
    .body(body).retrieve().body(String.class);
```

示例中 file 为 Path，baseUrl、accessKey 和 secret 由服务端配置提供，ApiSignProtocol 位于 `io.github.yilers.auth.api`。文件签名需先顺序读取一次，再发送相同内容。分片时按当前分片计算。客户端应同时检查 HTTP 状态及 JSON 的 code。外部业务前端直传时由其后端代办初始化、签名和确认，浏览器只接收短期上传地址。

## 登录管理路径

- GET /file/platform/list，POST /file/platform/save、/file/platform/test/{id}、/file/platform/deleteById/{id}。保存正文为 platform 对象和单独的 secret。编辑时传 id、version，secret 留空保留原值。
- GET /file/config/list，POST /file/config/save、/file/config/deleteById/{id}。启停、设置默认均通过保存配置完成。GET /file/config/grants/{id} 回显授权，POST /file/config/grant 传 id 和 credentialIds 全量替换。
- GET /file/upload/options 返回可选规则。GET /file/page 和 /file/task/page 支持 current、size、keyword，单页最多 100。POST /file/rename 传 id 和 name，禁止改变扩展名。

### 管理端批量操作和预览

| 方法与路径 | 说明 |
|---|---|
| GET /file/platform/capability/{id} | 返回平台分片、普通签名、分片签名和下载签名能力 |
| POST /file/upload/batch | 一个 multipart 请求内重复 files 部分，可选 configCode。最多 20 个小文件，共用请求体上限 |
| POST /file/findByIds | JSON 传 `{"ids":["11","12"]}`，按首次出现顺序返回已授权的文件 |
| POST /file/url/batch | 同上，返回 ID 对应的登录下载路径，仍需携带用户令牌 |
| POST /file/deleteByIds | 同上，批量移除逻辑记录。任一项无权访问则整批失败 |
| GET /file/platform/options | 文件列表的存储平台筛选项，只返回标识和名称 |
| GET /file/page | 支持 keyword、platformId、category 联合筛选。类型可选 IMAGE、VIDEO、AUDIO、PDF、TEXT、OTHER |
| GET /file/detail/{id} | 需要 `file:list:list`，仅具备下载权限时额外返回 bucket 和 objectKey |
| GET /file/preview/{id} | 需要 `file:list:download`，支持单段 Range，未列入预览类型的文件按附件返回 |
| GET /file/previewUrl/{id} | 需要 `file:list:download`，返回短期读取链接，时长沿用文件配置的 ttlSeconds |
| POST /file/share | 同时需要 `file:list:download` 和 `file:list:share`，返回可复制的链接 |
| GET /public/file/access/{publicCode} | 本地公开文件，无需登录，支持单段 Range。访问条件不满足时返回 404 |
| GET /public/file/{ticket} | 本地文件凭票据读取，无需登录。票据不存在或过期返回 404，支持单段 Range |

批量查询、获取路径、删除每次最多传 100 个 ID。前端上传队列按单个文件并发调用，批量接口可用于业务表单一次提交多份小附件。

### 复制文件链接

私有平台请求体示例为 `{"id":"2135948500544430081","seconds":900}`，时长只允许 900、3600、43200、86400 秒。公开平台（本地或 S3）只传 id。文件 ID 取自文件列表，服务端按当前租户和文件归属校验。

返回数据中的 `url` 若以 `/public/file/` 开头，调用方需拼接对外 API 根地址，包括代理前缀。S3 的完整 URL 要原样使用。公开地址的 `expireTime` 为空。公开平台的预览接口仍返回短期签名，便于指定响应媒体类型。

持有临时地址的人可在有效期内重复读取文件，包括浏览器获取的预览地址。分享权限控制专门的分享操作和时长选择，无法阻止有下载权限的人转发内容。避免记录完整地址。逻辑删除不会立即撤销已签发的 S3 地址。

本地公开分享返回形如 `/public/file/access/94c41f2b-220c-484d-8716-2b8c7e0681a5` 的相对地址。第一次分享时，为逻辑文件分配独立 UUID。重命名和重复分享不改变地址。秒传复用物理对象时，新生成的逻辑文件有自己的地址。预览接口继续使用临时票据，不会为文件创建公开链接。
