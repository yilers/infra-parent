# UPM 第三方认证设计

## 目标与边界

第三方认证用于让 UPM 自身账号绑定钉钉、飞书等外部身份，并在后续支持扫码或授权登录。第三方认证与 SSO 的职责不同：

- 第三方认证解决“用户如何登录 UPM”。
- SSO 解决“用户登录 UPM 后，如何免登录进入业务应用”。

当前已经实现第三方认证平台配置管理、个人绑定、解绑及已绑定账号登录 UPM。
不自动创建用户，也不在登录流程中同步组织架构。

## 模块位置

第三方认证属于用户身份体系，因此放在 UPM 内部：

- `upm-api`：配置实体、请求响应对象、平台枚举和服务接口。
- `upm-core`：配置管理业务、Controller、Mapper 和后续的平台 Provider。
- `common-core`：不放第三方认证业务代码，继续只提供通用工具能力。

当前不单独创建第三方认证模块。只有未来外部平台数量、协议实现和发布节奏明显独立于 UPM 时，再考虑拆分。

## 数据模型

表名为 `upm_third_auth_config`，每个租户、每个平台只能保留一条有效配置。支持钉钉 `dingTalk` 和飞书 `feiShu`。

主要字段如下：

| 字段 | 含义 |
| --- | --- |
| `tenant_id` | 所属租户，由服务端请求上下文确定 |
| `platform` | 第三方认证平台编码 |
| `client_id` | 平台 AppKey 或 Client ID |
| `client_secret` | 平台 AppSecret 或 Client Secret |
| `redirect_uri` | 平台授权完成后回到 UPM 个人中心的地址 |
| `scopes` | 逗号分隔的授权范围 |
| `operable` | 是否允许管理员修改 |
| `usable` | 是否启用 |
| `version` | 乐观锁版本号 |

本阶段允许 `client_secret` 以明文落库，但它受到以下边界约束：

- 查询接口和响应对象永远不返回原文，只返回 `secretConfigured`。
- 请求对象将该字段标记为只写，Swagger 不把它展示为响应字段。
- 操作日志隐藏该字段。
- `infra-start` 和 `upm-start` 单独关闭该 Mapper 的 DEBUG SQL 参数日志。
- 编辑时留空表示保留原值，不需要把原文回显到浏览器。

业务系统直接集成 `upm-core` 时，如果自行把 Mapper 日志开启为 DEBUG，也必须增加以下配置，避免密钥进入日志文件：

```properties
logging.level.io.github.yilers.upm.mapper.ThirdAuthConfigMapper=info
```

生产环境使用前，建议再增加独立的密钥加密组件；加密实现不能复用业务应用的 SSO 客户端密钥作为固定明文密钥。

## 管理接口

接口统一位于 `/thirdAuthConfig`：

| 接口 | 权限编码 | 说明 |
| --- | --- | --- |
| `GET /findAll` | `system:thirdAuth:list` | 查询当前租户配置，不返回密钥原文 |
| `POST /save` | `system:thirdAuth:add` | 新增配置，新增后默认停用 |
| `POST /update` | `system:thirdAuth:edit` | 修改配置，平台不可修改，密钥可留空 |
| `POST /usable` | `system:thirdAuth:usable` | 启停配置，启用前检查必要参数 |

管理接口不接收租户 ID，全部通过服务端登录上下文和 MyBatis Plus 租户插件隔离数据。

## 飞书企业自建应用

1. 在飞书开放平台创建企业自建应用，获取 App ID 和 App Secret。将实际前端地址（例如 `https://upm.example.com/third-auth-callback.html`）登记为[网页授权重定向地址](https://open.feishu.cn/document/server-docs/authentication-management/login-state-management/obtain-code)。确保用户在应用可用范围内，能完成授权并[读取登录用户信息](https://open.feishu.cn/document/server-docs/authentication-management/login-state-management/get)。
2. 发布应用后，进入 UPM 的系统管理 → 第三方认证 → 飞书，填入上述三项。默认授权范围可留空，需要额外 scope 时每行一个。保存后启用。App Secret 只在服务端使用。
3. 用已有 UPM 账号在个人中心绑定，再退出并选择飞书登录。测试非默认租户时使用带 `tenantCode` 的登录地址。校验失败请核对回调地址、应用可用范围和应用版本。
4. 如需同步部门和员工，请继续配置[组织同步](ORG_SYNC.md)。同步和登录必须使用同一应用。关联企业后，授权返回的 `tenant_key` 必须与已保存的企业一致。

## 账号绑定接口

账号绑定接口统一位于 `/thirdAuth/binding`，只要求用户已经登录 UPM，不需要菜单权限：

| 接口 | 说明 |
| --- | --- |
| `GET /findAll` | 查询当前用户各平台绑定状态 |
| `POST /authorize` | 生成五分钟有效的一次性 state 和第三方平台 OAuth2 授权地址 |
| `POST /bind` | 使用回调返回的授权码和 state 完成绑定 |
| `POST /unbind` | 物理删除当前用户的平台绑定，允许以后重新绑定 |

绑定流程如下：

1. 已登录用户在个人中心点击“立即绑定”。
2. UPM 把用户 ID、租户 ID 和平台编码写入 Redis 一次性 state，返回第三方平台授权地址。
3. 更换同一平台账号需要先解绑。平台回调携带 `state` 和授权码（飞书为 `code`，钉钉支持 `authCode`）。
4. 前端携带原 UPM token 调用绑定接口。
5. 后端一次性消费 state，校验它与当前登录用户、租户一致。
6. 后端使用授权码换取第三方平台用户 token 并读取当前第三方平台用户信息。
7. 只保存 OpenId、UnionId 和公开资料快照，不保存第三方平台 access token 或 refresh token。

推荐回调地址：

```text
https://upm.example.com/third-auth-callback.html
```

该地址必须与第三方平台开发者后台登记的回调地址一致。回调页会保留第三方平台返回的授权参数，再转到 Hash 路由下的个人中心完成绑定。
本地开发需要使用平台允许的测试回调地址，确保授权浏览器可访问。

## 第三方账号登录

登录接口位于 `/auth/third`，不要求用户已经登录：

| 接口 | 说明 |
| --- | --- |
| `POST /authorize` | 按租户编码生成五分钟有效的登录 state 和第三方平台授权地址 |
| `POST /login` | 一次性消费 state，使用授权码查询第三方平台身份并签发UPM token |

登录流程如下：

1. 登录页从 `tenantCode` 查询参数确定租户，未提供时使用默认租户编码 `yilers.com`。
2. 后端通过租户编码查询已启用的第三方平台配置，把租户 ID、平台和设备类型写入 Redis 一次性 state。
3. 授权回调页根据 `login_` state 前缀返回登录页，前缀只用于前端路由分流。
4. 后端消费 state，获取第三方平台用户身份，并在 state 对应租户内查询绑定关系。
5. 未绑定时明确拒绝登录，不根据第三方平台信息自动创建UPM用户。
6. 绑定存在时复用账号密码登录的租户、账号和应用状态校验，由 Sa-Token 签发原有UPM token。

其他租户使用独立登录入口时，应显式传入租户编码：

```text
https://upm.example.com/#/auth/login?tenantCode=example.com
```

## 租户初始化

创建新租户时，会从默认租户复制已经存在的第三方平台配置模板，但会清空：

- Client ID
- Client Secret
- 回调地址
- 授权范围

复制后的配置默认停用。平台类型和说明可以保留，避免管理员重复创建模板，同时不会把默认租户凭据泄露给新租户。

对于已有数据库，增量 SQL 只创建表、菜单和角色权限，不主动创建第三方平台配置记录。管理员首次进入页面后自行新增配置即可。

## 扩展其他平台

在平台枚举登记稳定编码，实现 `ThirdAuthProvider` 提供授权和身份读取。具备通讯录能力时再实现 `OrgSyncProvider`，按相同编码注册为 Spring Bean。管理页面根据 `implemented` 和 `supportOrgSync` 分别展示能力。登录、绑定与同步通过 `ThirdAuthIdentityResolver` 在当前租户和平台内匹配，两个标识同时存在时必须一致。

第三方登录成功后仍由 UPM 签发原有登录 token，现有角色、菜单、数据权限和 SSO 流程均保持不变。

## 数据库脚本

- 新库：直接执行 `sql/full/mysql.sql` 或 `sql/full/postgres.sql`。
- 已有 MySQL：执行 `sql/migration/20260923_third_auth.mysql.sql`。
- 已有 PostgreSQL：执行 `sql/migration/20260923_third_auth.postgres.sql`。
- 已执行上述配置迁移的数据库，再执行对应的 `20260924_third_auth_binding` 脚本。

执行增量脚本前应停止写入并备份数据库。`20260923` 脚本创建第三方认证配置表、菜单和四个按钮权限，
`20260924` 脚本只调整用户绑定表字段并补充唯一约束。

组织同步所需字段和索引请按[迁移说明](../../sql/migration/README.md)执行 `20261225_org_sync`。
