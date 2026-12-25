# UPM 用户权限中心

UPM 是 `infra-parent` 中的用户与权限管理模块，提供租户、应用、用户、部门、职位、角色、菜单按钮和数据权限等基础能力。

## 部署方式

UPM 支持两种互斥的接入方式：

1. 独立部署：运行 `upm-start`，业务系统通过 HTTP 或 SSO 使用统一权限中心。
2. 模块集成：业务系统依赖 `upm-api`、`upm-core`，并在自己的数据库中部署 UPM 表。此方式直接使用本地登录，不再连接另一套独立 UPM 做 SSO。

## 权限模型

数据按租户隔离。一个租户可以维护多个应用，应用下再按终端维护目录、菜单和按钮。角色属于租户，可同时勾选多个应用中的权限，用户通过角色获得权限。

客户端不得提交可信的租户 ID 或应用 ID。普通请求的用户和租户身份从 Sa-Token 登录态恢复；当前 UPM 管理端使用的应用由服务端 `upm.application-code` 配置确定。

数据权限支持全部、本部门及以下、本部门、自定义部门和仅本人。角色提供默认数据范围，用户数据权限配置用于业务上的显式覆盖。

业务接入示例见[行与列数据权限接入](../common/DATA_PERMISSION.md)，角色字段配置见[字段权限](FIELD_PERMISSION.md)。

## 新租户初始化

新租户以租户 1 为模板复制应用、菜单和租户管理员授权关系，只创建租户管理员。平台管理员只存在于租户 1。应用的 SSO 密钥、回调地址、推送地址和启用状态不会复制，新租户必须自行完成客户端配置。

平台管理员可以预览并同步租户 1 后续发生的应用菜单变化，具体规则见 [TENANT_PERMISSION_SYNC.md](TENANT_PERMISSION_SYNC.md)。

## 部门主管

部门管理可设置一位主管及多位副主管，任职记录保存在 `upm_dept_leader`。候选员工默认来自当前部门及下级，也可搜索本租户其他部门；后端始终校验用户与部门同租户且账号有效。只有获得 `system:dept:leader:edit` 按钮权限、且可管理目标部门的用户才能修改配置。用户列表展示当前有效的主管任职标签。

撤销或更换主管时，旧记录以当天为结束日期（不包含当天），保留任职历史；已有审批任务不会自动转交。部门主管身份本身不赋予角色或数据权限。后续 Flow 可通过 `DeptLeaderService.findCurrentByDeptId` 查询部门当前负责人。

## 本地运行

```bash
mvn clean install
cd upm/upm-start
mvn spring-boot:run -Dspring-boot.run.profiles=dev
```

完整数据库使用 `sql/full`，已有环境按时间顺序执行 `sql/migration`。本地连接信息只放在环境配置或环境变量中，不提交真实密码和密钥。

## 主要模块

- `common-auth`：Sa-Token 登录与权限适配。
- `common-web`：Web、MyBatis Plus、请求上下文和数据权限。
- `upm-api`：实体、请求响应对象和服务接口。
- `upm-core`：UPM 业务实现、控制器和 SSO Server。
- `upm-start`：独立部署入口。

## 登录与应用接入

- [SSO 认证中心](SSO.md)
- [SSO 客户端 JAR 接入](SSO_CLIENT.md)
- [SSO 客户端手工实现](SSO_CLIENT_MANUAL.md)
- [SSO 业务前端接入](SSO_CLIENT_FRONTEND.md)
- [双因素认证与恢复码](MFA.md)
- [第三方登录与绑定](THIRD_AUTH.md)

### 用户状态

用户管理 → 更多 → 修改状态，沿用 `system:user:edit` 权限及部门范围。不可操作自己的账号、受保护账号。停用仍在任的主管或副主管前先调整部门任职。

- `usable=1` 为正常。恢复正常会清空分类和原因，保留用户备注 `remark`。
- `usable=0` 禁止登录，`disableType` 为 1 停用、2 离职、3 封禁。封禁必须填写 `disableReason`，最多 500 个字符。可以直接变更停用分类。
- `POST /user/usable` 改为设置目标状态，例如 `{"id":"123","version":3,"usable":0,"disableType":2}`。版本冲突需要刷新列表。旧客户端只传 ID 的请求将被拒绝。普通新增默认启用，资料编辑不更改状态。
- 分页查询正常账号传 `data.usable=1`，按停用类型查询传 `data.disableType`。状态与密码错误触发的临时登录锁定独立。

- [钉钉与飞书组织同步](ORG_SYNC.md)
