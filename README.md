# infra-parent

infra-parent 是一套基于 Spring Boot 4 的多租户基础服务，核心提供 UPM（User Permission Management）用户权限中心。它既可以作为统一认证与权限中心独立部署，也可以通过 Maven 模块直接集成到业务系统。

项目当前已经覆盖租户、应用、组织、RBAC、数据权限、SSO 和第三方账号登录等基础能力。1.2.0 新增工作流定义设计、个人审批中心和短链服务；文件、通知仍是预留模块，具体业务流程后续按需接入。

## 核心能力

- 多租户：基于 MyBatis Plus 租户插件隔离业务数据，用户登录后由服务端登录态恢复租户上下文。
- 应用管理：一个租户可以维护多个应用，应用下可继续按 Web、App 等终端配置目录、菜单和按钮。
- RBAC：角色属于租户，可同时获得多个应用的菜单按钮权限，用户通过角色获得权限。
- 组织管理：用户、部门、职位和角色统一管理。
- 数据权限：支持全部、本部门及以下、本部门、自定义部门和仅本人，并支持用户针对业务接口覆盖角色默认范围。
- 租户权限同步：租户 1 作为平台模板，可将应用和菜单按钮增量同步到其他租户。
- SSO：基于 Sa-Token SSO 模式三实现统一登录，不要求 UPM 与业务系统共享 Redis。
- 第三方登录：当前支持钉钉配置、账号绑定、解绑及已绑定账号直接登录 UPM。
- 工作流：流程定义设计、版本与发布，个人待办/已办/我发起的、运行图和审批记录，支持本人任务通过与退回；新增独立的[请假业务示例](doc/flow/flow-leave.md)，支持草稿、首次提交自动完成申请节点、退回修改、原实例重新提交和授权业务详情；支持申请人、部门副主管及上级主管等[动态办理人规则](doc/flow/flow-assignees.md)。
- 短链：多租户域名、路径配置、自动号段或自定义短码，支持本地调用、系统签名调用和公开跳转。
- 基础能力：统一响应、异常处理、日志、缓存、分布式锁、限流和 API 文档。[分布式锁与限流用法](doc/DISTRIBUTED_CONTROL.md)包含统一SpEL规则、身份上下文和旧写法迁移说明。

## 权限模型

```text
租户
├── 应用 A
│   ├── Web 端
│   │   └── 目录 / 菜单 / 按钮
│   └── App 端
│       └── 目录 / 菜单 / 按钮
└── 应用 B
    └── Web 端
        └── 目录 / 菜单 / 按钮

用户 ──分配──> 角色 ──授权──> 不同应用、终端下的菜单按钮
```

- 应用编码在租户内唯一。
- 角色在租户内共享，不需要为每个应用重复创建角色。
- 菜单和按钮属于具体应用及终端，登录后按当前应用返回对应权限。
- 客户端不再通过请求头提供可信租户 ID，用户和租户信息从 Sa-Token 登录态中获取。

## 技术栈

| 类型 | 技术 |
| --- | --- |
| 构建 JDK | JDK 25（产物目标版本为 Java 21） |
| Web 框架 | Spring Boot 4.2.0 |
| ORM | MyBatis Plus 3.5.18.1 |
| 数据库 | MySQL 5.7 / 8.x（同时提供 PostgreSQL SQL 脚本） |
| 缓存 | Redis、Redisson、JetCache |
| 认证授权 | Sa-Token 1.46.0 |
| API 文档 | Knife4j-next |
| 工具库 | Hutool 7 |
| 动态线程池 | Dynamic-TP |
| 任务调度 | PowerJob |

## 项目结构

```text
infra-parent
├── common
│   ├── common-core       # 基础工具、常量和通用模型
│   ├── common-api        # 跨模块公共 API 模型
│   ├── common-auth       # Sa-Token 认证授权封装
│   ├── common-redisson   # Redisson、分布式锁和限流
│   ├── common-web        # Web、MyBatis Plus、数据权限和 API 文档
│   └── common-sso-client # 独立业务应用按需引入的 SSO 客户端
├── upm
│   ├── upm-api           # UPM 实体、请求响应对象和服务契约
│   ├── upm-core          # UPM 业务、HTTP 接口、SSO Server 和内置前端
│   └── upm-start         # UPM 独立部署入口
├── file                  # 文件服务预留模块（规划中）
├── shortlink             # 短链 API 契约与实现
├── notice                # 站内消息、邮件与模板服务
├── flow                  # Warm-Flow 1.8.9 工作流底座、流程定义与个人审批中心
├── ai                    # AI 能力预留模块
├── infra-start           # 基础能力统一部署入口
├── doc                   # 架构与接入文档
├── sql                   # 全量初始化与增量升级脚本
└── bin                   # 本地安装和发布脚本
```

`infra-start` 用于将多个基础能力组合成一个大单体服务；`upm-start` 只启动 UPM，适合独立部署或后续微服务拆分。Docker 部署、外部配置及可选 MySQL/Redis 容器的使用方法见 [Docker 部署文档](docker/README.md)。

前端项目独立维护在 [infra-parent-web](https://github.com/yilers/infra-parent-web)，生产构建产物会放入 `upm-core`，因此启动后端即可访问管理端页面。

## 快速开始

### 环境要求

- JDK 25
- Maven 3.9+
- MySQL 5.7 或 8.x
- Redis 6.0+

Sa-Token 1.46.0 的 Redis 适配使用 `SET KEEPTTL`，运行环境必须支持 Redis 6.0+；Redis 5.x 及更早版本可能报 `ERR syntax error`。参见 [Sa-Token 官方兼容说明](https://sa-token.com/more/common-questions.html)。仓库和发布产物统一使用根 POM 中的 Sa-Token 版本，不内置旧 Redis 兼容实现。

仅本地开发仍使用旧 Redis 时，可在 IDEA 的 Maven Profiles 中启用 `infra-start` 的 `dev-redis-legacy` 并重新加载 Maven。该 Profile 加载现有 `dev` 环境配置，并通过 Sa-Token BOM 将统一启动模块的运行依赖切换为 `1.45.0`，不修改根 POM，也不改变 `upm-core` 等业务模块的发布依赖。命令行可使用 `mvn -pl infra-start -am package -Pdev-redis-legacy`。

`dev-redis-legacy` 默认不激活，仅用于本机调试；正式构建及发布时不要启用，IDEA 中也应取消勾选，并在 Redis 6.0+ 环境验证账号登录、会话更新及 SSO 登录和注销。本地兼容模式不代表发布产物支持旧 Redis，也不作用于 `upm-start` 独立启动器。业务模块仍按正式版本编译，使用新增的 Sa-Token API 后需重新确认本地兼容模式是否适用。

仓库同时维护 PostgreSQL 全量及增量脚本，并提供 MySQL、PostgreSQL JDBC 驱动；使用 PostgreSQL 时需要调整数据源配置，部署前还应在目标数据库验证所需功能的兼容性。

IP归属地查询将内嵌的IPv4数据库加载到内存；IPv6采用无缓存的文件查询，首次使用时流式复制到JVM临时目录（`java.io.tmpdir`），因此该目录需可写并有足够磁盘空间。正常退出时关闭查询器并删除临时文件；强制终止进程可能遗留文件，应在确认所属进程已停止后清理。更新内嵌IP数据库后需重新构建并重启，运行中的查询器不会热加载。

### 1. 初始化数据库

MySQL：

```bash
mysql -u root -p infra < sql/full/mysql.sql
```

新数据库只执行 `sql/full/` 中对应的全量脚本；已有数据库按时间顺序执行 `sql/migration/` 中尚未应用的增量脚本，不要重复执行全量脚本或已经执行过的迁移。

完整说明见 [SQL 执行说明](sql/README.md)。

### 2. 配置运行环境

统一启动时修改：

```text
infra-start/src/main/resources/application-dev.properties
```

仅启动 UPM 时修改：

```text
upm/upm-start/src/main/resources/application-dev.properties
```

至少需要配置数据库和 Redis。真实密码、第三方平台密钥及 API Key 应通过环境变量或部署平台的密钥管理功能注入，不要提交到 Git。

启用 SSO 前还需要生成用于加密客户端密钥的主密钥：

```bash
openssl rand -base64 32
export UPM_SSO_SECRET_KEY="替换为上一步生成的固定值"
```

该值必须由部署平台长期安全保存。应用密钥加密入库后不能随意重新生成，否则已有密文将无法解密。

### 3. 编译安装

```bash
mvn clean install
```

也可以使用安装脚本：

```bash
cd bin
./install.sh
```

### 4. 启动服务

统一启动全部基础模块：

```bash
cd infra-start
mvn spring-boot:run -Dspring-boot.run.profiles=dev
```

只启动 UPM：

```bash
cd upm/upm-start
mvn spring-boot:run -Dspring-boot.run.profiles=dev
```

启动后访问：

- 管理端：http://localhost:9000/index.html
- API 文档：http://localhost:9000/doc.html
- 健康检查：http://localhost:9000/actuator/health

默认账号：

| 类型 | 账号 | 密码 |
| --- | --- | --- |
| 平台管理员 | `platform@yilers.com` | `yilers@123` |
| 默认租户管理员 | `admin@yilers.com` | `yilers@123` |

首次登录后建议立即修改默认密码。

## 租户与应用

租户 1 是平台模板租户，内置基础管理应用。平台管理员可以维护模板应用、菜单和按钮，并在租户管理页面预览、同步其他租户的权限差异。

创建新租户时会自动完成：

1. 创建默认部门、租户管理员角色和租户管理员账号。
2. 复制租户 1 已有的应用、终端、菜单按钮及租户管理员默认权限。
3. 保留平台菜单与模板菜单的来源关系，便于后续执行幂等增量同步。
4. 清空应用的 SSO 密钥、回调地址、注销推送地址和启用状态，避免租户之间共享客户端凭据。
5. 复制第三方认证平台模板，但不复制 Client ID、Client Secret 和回调配置。

目标租户可以继续创建自己的应用和菜单。租户自建菜单不会被平台同步覆盖。

详细规则见 [租户应用菜单同步](doc/upm/TENANT_PERMISSION_SYNC.md)。

## SSO 单点登录

独立部署模式下，UPM 作为统一认证中心。业务系统在 UPM 中配置为租户应用，并使用以下客户端标识：

```text
{tenantCode}:{applicationCode}
```

例如：

```text
yilers.com:oa
```

应用可以配置名称、编码、Logo、首页地址、回调地址白名单、注销推送地址、SSO 开关和客户端密钥。

登录流程：

1. 业务前端跳转到 UPM 的 `/sso/authorize` 页面。
2. 用户复用现有 UPM 登录页完成登录；已有 UPM 登录态时不再输入账号密码。
3. UPM 校验租户、应用、用户权限和回调白名单，签发短时一次性 ticket。
4. 业务前端把 ticket 交给自己的后端。
5. 业务后端使用应用客户端密钥，通过 `/sso/pushS` 校验 ticket 并获取租户、应用、用户、角色、菜单、按钮及数据权限上下文。
6. 业务后端签发自己的登录 token，供本系统前端访问业务接口。

UPM 与业务系统不需要共享 Redis，客户端密钥只允许保存在业务后端。UPM token、业务 token 和一次性 ticket 的职责彼此独立。

完整协议、安全边界和接口示例见 [SSO 接入文档](doc/upm/SSO.md)。

独立业务应用可按需引入 `common-sso-client`，使用 UPM 登录和应用权限，并建立自己的 Sa-Token 会话。接入方式见 [客户端 JAR 使用指南](doc/upm/SSO_CLIENT.md)、[手工实现指南](doc/upm/SSO_CLIENT_MANUAL.md) 和 [前端接入指南](doc/upm/SSO_CLIENT_FRONTEND.md)。

## 钉钉第三方登录

第三方认证用于解决“用户如何登录 UPM”，与用于进入业务应用的 SSO 是两套不同流程。

当前已实现：

- 按租户维护钉钉 Client ID、Client Secret、授权回调地址和授权范围。
- 已登录用户在个人中心绑定、查看和解绑自己的钉钉账号。
- 登录页使用已经绑定的钉钉身份直接登录 UPM。
- 登录成功后继续签发原有 UPM token，角色、菜单、数据权限和 SSO 流程保持不变。

当前不会根据钉钉身份自动创建 UPM 用户，也不会在登录回调中同步钉钉部门和组织架构。用户必须先登录 UPM 并完成账号绑定，后续才能使用钉钉登录。

推荐授权回调地址：

```text
https://upm.example.com/third-auth-callback.html
```

完整配置、绑定及登录流程见 [第三方认证文档](doc/upm/THIRD_AUTH.md)。

## 接入方式

### 独立部署

运行 `upm-start`，业务系统通过 HTTP 和 SSO 使用 UPM。业务数据库与 UPM 数据库可以完全独立，适合统一认证中心和多业务系统场景。

### 模块集成

业务启动器直接依赖 `upm-core`，在自己的数据库中部署 UPM 表，使用本地 Service、登录和权限能力：

```xml
<dependency>
    <groupId>io.github.yilers</groupId>
    <artifactId>upm-core</artifactId>
    <version>1.2.0</version>
</dependency>
```

只需要实体、请求响应对象或服务契约时，可以依赖 `upm-api`。建议业务模块同样采用 `api + core + start` 分层。

上面的依赖版本对应 `1.2.0` 发布版本；后续开发期间示例保持最近一次正式发布版本。源码构建版本由父 POM 的 `revision` 决定，无需在每条 Maven 命令中重复指定。

模块集成与独立 SSO 是两种不同部署方式：业务系统已经集成本地 `upm-core` 和 UPM 数据表时，通常直接使用本地登录，不再连接另一套独立 UPM。

部门管理支持设置主管和副主管，任职关系保存在 `upm_dept_leader`；用户列表会展示当前任职标签。主管身份是组织信息，不会自动授予角色、菜单或数据权限。已有数据库升级时执行对应的 `20261014_dept_leader` 增量脚本，并为其他租户同步新按钮后按需授权。

登录后的租户名称、系统标题和Logo通过 `GET /tenant/current` 获取，只需有效登录态，由服务端确定当前租户，不接受目标租户ID；仅返回展示字段。租户管理详情接口仍校验租户管理或日志功能权限以及目标租户访问范围。

用户、角色、部门、应用管理提供查看入口，复用编辑抽屉的只读模式，持有列表权限即可查看已有可见记录，内置不可操作记录也可查看。详情优先复用列表展示数据，角色复用已有详情接口；用户手机号、邮箱沿用列表的隐藏和脱敏结果，应用不展示密钥明文，修改操作仍需原编辑权限。

用户新增、编辑、批量录入和角色分配用户统一检查角色分配范围：只可新增分配当前租户的启用角色，平台管理员角色仅允许平台管理员分配。角色分配用户还会校验目标用户的租户和部门数据范围；保存时保留已有但当前操作者无权管理的角色、用户关联。

内置角色编码由系统初始化维护，管理接口禁止新建或重命名为内置编码。租户列表、详情、更新及登录策略按目标租户授权：普通管理用户仅可访问本租户，只有平台租户下的平台管理员可跨租户管理或创建租户。用户和日志分页只接受白名单排序字段及 `asc`、`desc` 方向，不接受 SQL 表达式。

用户列表的平台用户可见性始终由服务端身份计算。用户数据权限管理校验目标用户的租户和部门范围，禁止修改不可操作用户；角色详情遵守平台角色隐藏规则，并校验功能权限。部门新增、移动和排序检查操作范围，移动时同时检查受影响的子部门、阻止循环并更新子树层级；顶层部门新增或迁入要求全部部门的数据范围。

## 数据权限

角色默认数据范围支持：

- 全部数据
- 本部门及以下
- 本部门
- 自定义部门
- 仅本人

用户数据权限可以针对具体业务接口覆盖角色默认范围。业务接口使用 `@DataPermissionResource` 标记可配置接口，并以 Spring 实际匹配的路由模板保存资源路径，因此 `/user/{id}` 不会退化成具体 ID 的动态地址。Mapper 使用 `@DataPermission` 声明主表、部门字段和创建人字段。

示例：

```java
@InterceptorIgnore(tenantLine = "true", dataPermission = "false")
@DataPermission(tableName = "upm_log", deptField = "dept_id", userField = "create_id")
Page<LogInfoResponse> findByPage(@Param("page") Page<?> page,
                                 @Param("request") BasePageRequest<Log> request);
```

未配置 `columnValue` 时，继续使用默认部门/本人范围：`null` 表示全部、空集合表示无权限、`[-1]` 表示仅本人，其他ID按部门过滤。SQL有别名时使用当前表别名，例如 `l.dept_id IN (...)` 或 `l.create_id = 当前用户ID`。

特殊业务可通过 `columnName + columnValue` 覆盖默认范围，例如项目管理权限：

```java
@DataPermission(
    tableName = "biz_order",
    columnName = "project_id",
    columnValue = "@projectScope.getCurrentProjectIds()"
)
List<OrderInfo> findOrders();
```

`@projectScope` 是Spring Bean名称，方法应返回允许访问的ID集合；表达式不额外包SpEL单引号。自定义集合为空时生成 `1 = 0`，返回null、非集合、非法ID或表达式执行失败时拒绝执行，不回退默认范围。查询 `biz_order o` 时自动生成 `o.project_id IN (...)`，`columnName` 填字段名，不手工填写别名。自定义范围不把 `-1` 当作“全部”或“仅本人”，它只是一个普通ID。

表达式可以使用真实方法参数、MyBatis `@Param` 名称及 `#arg0/#p0/#a0` 位置别名，也可使用 `T(...)` 静态调用；例如 `{T(cn.dev33.satoken.stp.StpUtil).getLoginIdAsLong()}` 返回只包含当前用户的集合。方法参数仅在注解经Spring切面建立上下文时可用；SQL Handler直接解析Mapper注解的回退路径没有真实参数，参数表达式无法解析时会拒绝执行。权限ID应从服务端可信授权查询中取得，不能将客户端提交的筛选ID集合直接当作授权范围。

自定义表达式统一返回ID集合，不再把结果当作原始SQL片段。一个受注解保护的方法执行多条SQL时，上下文持续有效；联表按声明的真实表名匹配并使用各自别名。嵌套方法退出后恢复外层范围，最外层方法结束后清理线程上下文。

联表过滤仍受MyBatis Plus解析器支持范围约束：本次回归覆盖普通 `INNER JOIN`、`LEFT JOIN` 和同表多别名；无ON条件的 `CROSS JOIN` 在当前插件中可能漏处理部分关联表，不应直接用于受保护查询，需改用经过验证的关联写法或单独补充权限条件并验证。

字段权限按响应VO声明的业务字段配置，支持隐藏、脱敏、完整显示及独立修改权限；不再通过SQL移除数据库列。详见[字段权限接入说明](doc/upm/FIELD_PERMISSION.md)。

## 通知服务（Notice）

支持多租户站内公告/定向消息、个人消息中心与铃铛分类未读统计，以及租户SMTP配置、HTML/纯文本/Markdown邮件模板、异步发送和失败重试。通知模块通过Provider获取宿主基础数据，不直接依赖UPM实现。已有库须先执行Notice增量SQL，再启用任务扫描；使用邮件还需配置独立加密主密钥与SMTP账号。详见 [Notice接入说明](doc/notice/README.md)。

## 文档

- [文档总览与模块边界](doc/README.md)
- [UPM 模块说明](doc/upm/README.md)
- [SSO 接入设计](doc/upm/SSO.md)
- [第三方认证设计](doc/upm/THIRD_AUTH.md)
- [短链与系统调用接入](doc/shortlink/README.md)
- [租户应用菜单同步](doc/upm/TENANT_PERMISSION_SYNC.md)
- [工作流说明](doc/flow/README.md)
- [通知服务接入](doc/notice/README.md)
- [文件服务规划](doc/file/README.md)
- [SQL 执行说明](sql/README.md)

## 常用命令

```bash
# 完整构建
mvn clean install

# 跳过测试构建
mvn clean install -DskipTests

# 打包
mvn clean package -DskipTests

# 显式运行测试
mvn test -DskipTests=false

# 查看依赖树
mvn dependency:tree
```

## 截图

### 系统管理
![启动页面](img/01_loading.png)
![登录页](img/02_login.png)
![租户管理](./img/03_租户管理.png)
![应用管理](./img/04_应用管理.png)
![第三方认证配置](img/05_第三方认证.png)
![菜单权限](img/06_菜单按钮.png)
![角色分配菜单权限](./img/08_角色分配菜单.png)
![用户业务数据权限](./img/09_用户单独接口业务数据权限配置.png)
![日志列表](./img/10_日志.png)
![接口文档](./img/11_接口文档.png)

### OA审批
![流程定义列表](./img/21_流程定义.png)
![流程定义新建基础设置](./img/22_流程定义基础设置.png)
![节点属性设置](./img/23_节点属性设置.png)
![节点拓展设置](./img/24_节点拓展设置.png)
![节点办理人设置](./img/25_节点办理人设置.png)
![请假申请提交](./img/26_请假申请提交.png)
![请假提交流程详情](./img/27_请假提交流程详情.png)
![流程节点办理人我的待办列表](./img/28_流程节点办理人我的待办列表.png)
![办理人处理通过或退回](./img/29_办理人处理通过或退回.png)
![审批记录.png](./img/30_审批记录.png)
![办理人处理审核-配置可委派或转办](./img/31_办理人处理审核-配置可委派或转办.png)
![委派人选择](./img/32_委派人选择.png)
![审批完成后配置抄送人-抄送人列表](./img/33_审批完成后配置抄送人-抄送人列表.png)

## 许可证

[Apache License 2.0](LICENSE)
