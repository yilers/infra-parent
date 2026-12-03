# 业务应用接入 UPM SSO

独立部署的业务系统通过 UPM 登录，用一次性 ticket 获取当前应用的用户、菜单和权限，再由业务后端签发自己的 Sa-Token。有效的 UPM 登录态可以让用户在多个应用间免输密码。业务数据库和 Sa-Token 会话存储可以独立，业务后端多实例部署时共享自身的会话存储。

- **使用 JAR**。基于 Infra 的 Spring Boot 4 业务系统引入 `common-sso-client`，按本文配置。
- **自行实现**。在业务项目里配置 Sa-Token 原生客户端、Controller 和会话处理。 [手工接入指南及完整 Java 示例](SSO_CLIENT_MANUAL.md)
- 两种后端接法都支持内嵌 HTML 和独立前端。 [前端接入指南](SSO_CLIENT_FRONTEND.md)

## 1. 在 UPM 配置应用

在用户所属租户下创建应用，例如租户编码 `yilers.com`、应用编码 `oa`，完整客户端标识为 `yilers.com:oa`。打开应用的单点登录开关，生成并保存客户端密钥，填写如下地址。

| UPM 应用设置 | 内嵌页面示例 | 独立前端示例 |
| --- | --- | --- |
| 应用首页 | `https://oa.example.com/home.html` | `https://oa.example.com/` |
| 授权回调地址 | `https://oa.example.com/sso-callback.html` | `https://oa.example.com/sso/callback` |
| 注销推送地址 | `https://oa.example.com/sso/pushC` | `https://oa-api.example.com/sso/pushC`，也可使用 UPM 后端可达的内网地址 |

授权回调由浏览器访问，必须与业务端配置的 `callback-url` 完全一致。注销推送由 UPM 后端访问，需要指向业务后端。为该应用建立当前终端的菜单和按钮，再分配给至少一个角色。用户同时需要属于该租户并拥有该应用的有效权限。

每个应用的客户端密钥保存在业务后端环境变量里。UPM 服务端的 `UPM_SSO_SECRET_KEY` 用于加密应用密钥，留在 UPM 服务端。租户复制应用时，原租户的 SSO 密钥与回调配置不会跟着复制。

## 2. 在业务后端引入客户端 JAR

```xml
<dependency>
    <groupId>io.github.yilers</groupId>
    <artifactId>common-sso-client</artifactId>
    <version>${infra.version}</version>
</dependency>
```

`infra.version` 是业务项目定义的版本属性，也可以直接填与项目其他 Infra 模块一致、且已包含该模块的实际版本。开发版可在 Infra 仓库用 `mvn -pl common/common-sso-client -am install` 安装到本地 Maven 仓库。JAR 会传递引入 `common-web`、`common-auth` 和 `sa-token-sso`。使用 Infra 鉴权的启动类启用 `@EnableAuth`，并沿用项目的全局异常处理。

在业务后端的 `application.properties` 或对应环境配置中填写：

```properties
upm.sso.client.server-url=http://upm:9000
upm.sso.client.authorize-url=https://upm.example.com/#/sso/authorize
upm.sso.client.client-id=yilers.com:oa
upm.sso.client.secret-key=${UPM_SSO_CLIENT_SECRET}
upm.sso.client.callback-url=https://oa.example.com/sso/callback

sa-token.token-name=Authorization
sa-token.token-prefix=Bearer
sa-token.is-read-cookie=false
```

| 配置 | 谁使用 |
| --- | --- |
| `server-url` | 业务后端访问 UPM 后端，用来校验 ticket 和通知单点注销 |
| `authorize-url` | 浏览器访问 UPM 授权页，当前 UPM 前端使用 `/#/sso/authorize` |
| `client-id`、`secret-key` | 业务后端完成应用识别和签名 |
| `callback-url` | 浏览器返回业务前端，内嵌部署改为自己的 `sso-callback.html` 地址 |

配置 `client-id` 后自动启用客户端。其他必填项缺失时，应用启动会提示。已有自定义 SSO Controller 的项目可设 `upm.sso.client.web-enabled=false`，再注入 `UpmSsoClientService` 使用服务层。使用本地 token 时，业务 Sa-Token 的存储空间应和 UPM 隔离。

## 3. 使用默认接口和业务权限

| 接口 | 用法 |
| --- | --- |
| `GET /sso/config` | 给浏览器返回公开授权地址、客户端标识和回调地址 |
| `POST /sso/login` | 提交 JSON `{"ticket":"…"}`，从 `data` 读取本地 token、请求头名、前缀、有效期和应用首页 |
| `GET /sso/current` | 发送业务 token，读取当前用户、租户、应用、角色、菜单、权限码和数据范围 |
| `POST /sso/logout` | 发送业务 token，触发单点注销。UPM 不可达时仍退出本地会话 |
| `GET /sso/pushC` | UPM 后端发送签名的注销推送，由 Sa-Token 验签 |

前置网关或宿主自定义了登录拦截时，允许未登录请求进入 `/sso/config`、`/sso/login`、`/sso/pushC` 和前端登录、回调资源。其余业务接口继续使用会话鉴权，并通过 `@SaCheckPermission("oa:approval:approve")` 等注解检查业务权限。

- 宿主没有提供 `AuthService` 时，客户端默认从当前业务 token 的会话读取角色和权限。宿主已有实现时，可注入 `UpmSsoClientService`，用 `current()` 读取会话上下文。
- 有业务准入规则时，实现 `UpmSsoLoginPolicy`，在签发 token 前检查员工状态等条件。业务可以用 UPM 用户 ID 查询本地员工资料。Sa-Token 登录 ID 沿用 UPM 用户 ID，供签名注销推送匹配。
- 需要租户 SQL 隔离时，由业务请求拦截器读取 `current().application().tenantId()` 和用户 ID，写入可信请求上下文，并在请求结束后清理。部门数据范围由业务查询应用，列权限由业务接口执行。
- 菜单、角色和权限是换票时的快照。权限变更可在重新登录后获取。要求立即撤权的业务需主动使旧会话失效或刷新权限。

前端部署、按钮、回调代码、退出与联调步骤见 [业务前端接入指南](SSO_CLIENT_FRONTEND.md)。需要自行实现 Java 客户端时，见 [手工接入指南](SSO_CLIENT_MANUAL.md)。
