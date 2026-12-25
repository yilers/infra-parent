# 应用及 SSO 改造迁移

本目录脚本需人工执行，不会随服务启动自动执行。已有数据库不要重新运行初始化脚本。

## 执行顺序

1. 停止后端写入，备份数据库；先在备份副本验证。
2. 确认租户 1 存在，菜单的 `tenant_id` 非空且对应有效的租户记录，未删除菜单的父级存在且属于同租户、同设备端。修复孤儿菜单后再迁移。
3. 确认尚无 `upm_application` 表和 `upm_permission.app_id` 列；菜单中没有 `system/application/index` 组件或 `system:application:*` 权限编码。每租户现有应用管理路由不得与新建的 `application` 路由冲突。
4. 选择数据库对应的 `20260907_application.mysql.sql` 或 `20260907_application.postgres.sql`，完整执行一次。MySQL DDL 会隐式提交，失败不能依赖事务回滚；恢复备份后排查，不要盲目重跑。
5. 部署前后端，重启后端并重新登录，刷新动态菜单。
6. 已完成应用改造的数据库继续执行对应的 `20260918_sso` 脚本，为应用表增加 SSO 配置字段。该脚本不会自动启用任何存量应用，也不会生成客户端密钥。
7. 已完成SSO改造的数据库继续执行对应的 `20260923_third_auth` 脚本，创建第三方认证平台配置表，并为每个租户增加配置菜单及按钮。该脚本不会生成任何第三方平台配置或凭据。
8. 继续执行对应的 `20260924_third_auth_binding` 脚本，扩展第三方用户标识长度并增加账号绑定唯一约束。执行前必须确认脚本顶部三组重复检查都没有返回结果。
9. 继续执行对应的 `20260925_tenant_permission_sync` 脚本，为菜单增加模板来源字段，并为平台管理员增加租户应用菜单同步权限。历史测试租户不会自动建立来源关系，同步接口会拒绝处理，应删除后使用新流程重新创建。
10. 继续执行对应的 `20260929_tenant_login_policy` 脚本，创建租户账号密码登录策略表，并为存量有效租户初始化“10分钟内失败3次、锁定10分钟”的默认策略。策略使用物理删除，删除记录后对应租户不限制密码失败次数。
11. 继续执行对应的 `20260929_user_login_unlock` 脚本，为平台模板增加“解除登录锁定”按钮权限。其他租户在租户管理中同步应用菜单后，再由租户管理员按需授权角色。
12. 已执行用户批量新增迁移的数据库，继续执行对应的 `20261014_dept_leader` 脚本，为已有 `upm_dept_leader` 表补索引并增加“设置主管”按钮。执行前确认按钮 ID `196`、权限编码 `system:dept:leader:edit` 和两个索引均不存在；成功后不要重复执行。其他租户通过“同步应用菜单”获得按钮，再按需授权角色。
13. 接入 Flow 时，先确认数据库没有 `flow_definition`、`flow_node`、`flow_skip`、`flow_instance`、`flow_task`、`flow_his_task`、`flow_user` 表，再执行对应的 `20261016_flow` 脚本一次。该脚本只创建 Warm-Flow 1.8.9 的七张引擎表，不新增菜单或业务数据；已有 Warm-Flow 库应单独评估升级，不能直接重跑建表脚本。
14. 流程定义管理接口需要执行对应的 `20261016_flow_definition_permissions` 脚本一次。执行前检查菜单 ID `197~203` 均未占用；脚本先给模板租户添加暂时隐藏的“OA审批 / 流程定义”菜单及五个按钮，并授权默认两种管理员角色。其他租户通过“同步应用菜单”获取，再按需授权角色。流程定义前端上线后再执行 `20261016_flow_definition_menu`，启用模板及已同步菜单，补齐页面组件路径；已经执行 permissions 脚本的库不要重复执行它。

执行第 7 步前，确认数据库中不存在 `upm_third_auth_config` 表、`system/third-auth/index` 组件和 `system:thirdAuth:*` 权限编码。该脚本不是幂等脚本，已经执行成功后不要重复执行。

新数据库只执行 `sql/full/` 中对应数据库的全量脚本，不再执行本次迁移。本增量脚本为每个已有租户创建不可操作的内置应用（编码 `infra`），将已有菜单关联到它；原菜单 ID、`operable`、启停状态、授权关系都保留。新增应用管理菜单及四个按钮默认授予该租户的平台管理员和租户管理员。完整目录及用法见 [SQL 说明](../README.md)。

## 审批中心迁移（20261019）

已完成 Flow 七张表和流程定义菜单迁移的库，执行对应的 `20261019_flow_inbox` 一次。先停写、备份，确认模板租户1的infra应用下恰有一个 `menu_url='flow'` 的OA目录，且尚无 `flow/todo/index`、`flow/done/index`、`flow/started/index` 组件和 `idx_flow_*` 本脚本索引。

脚本使用现有最大菜单ID之后的连续6个ID，新增3个页面和3个查询按钮，并授权默认管理员角色。其他租户通过同步应用菜单获得，普通角色需要按需授权。执行后重新登录刷新菜单。MySQL DDL会隐式提交，部分失败时先核对已生效语句，不要盲目重跑。新库只执行全量脚本。

查询脚本执行后，继续执行对应的 `20261019_flow_task_actions` 一次，增加待办菜单的通过、退回按钮并授权默认管理员角色。确认尚无 `flow:task:pass`、`flow:task:reject` 权限；同样在停写期间从最大ID之后连续分配两个ID。其他租户同步菜单后按需授权。两批脚本均不创建测试流程或业务申请单。

## 核验

### 请假申请迁移（20261019_flow_leave）

已完成审批中心两批迁移的库，停写、备份后执行对应的 `20261019_flow_leave` 一次。确认尚无 `flow_ext_leave` 表、`flow/leave/index` 菜单及 `flow:leave:*` 按钮，且模板租户1的infra应用下恰有一个OA目录。脚本只新增业务表、请假菜单和五个按钮，并将公共四个页面的默认排序校正为1至4，保留是否可操作、启停和原授权；请假页面排序5。其他租户同步应用菜单后授权并重新登录。

新库只执行全量脚本。脚本不创建或发布流程，提交时由服务端使用当前租户已发布的 `leave` 流程，配置项为 `flow.leave.flow-code`。站内抄送由后续独立增量提供；附件和外部通知尚未接入，详细使用见 [请假说明](../../doc/flow/flow-leave.md)。

### 节点自动抄送迁移（20261020_flow_cc）

已完成请假及审批中心增量的库，停写、备份后执行对应的 `20261020_flow_cc` 一次。先确认没有 `flow_cc` 表、`flow/cc/index` 菜单和 `flow:cc:list` 按钮，模板租户1的infra应用下恰有一个OA目录。脚本新增接收记录表、“抄送我的”菜单和查询按钮；菜单ID使用现有最大值后的连续2个ID，每条插入只读取一次临时表，兼容MySQL 5.7。请假菜单排序后移至6，保留原ID和授权。其他租户同步应用菜单并授权，重新登录后可见。新库只执行全量脚本。

### 申请人拿回与撤销迁移（20261021_flow_instance_actions）

已完成审批中心、请假及抄送迁移的库，停写、备份后执行对应的 `20261021_flow_instance_actions` 一次。执行前确认模板租户1尚无 `flow:instance:take-back`、`flow:instance:revoke` 权限，且infra应用下恰有一个“我发起的”菜单。脚本为该菜单新增两个按钮并授权默认管理员角色；ID从现有最大值后连续分配，兼容MySQL 5.7。其他租户同步应用菜单后按需授权。新库全量脚本已包含，不执行增量。

### 待办转办与委派迁移（20261022_flow_task_transfer）

已完成 `20261019_flow_task_actions` 的库，停写、备份后执行对应的 `20261022_flow_task_transfer` 一次。执行前确认模板租户1的待办菜单存在，且尚无 `flow:task:transfer`、`flow:task:delegate` 按钮权限。脚本在“我的待办”下新增“转办”和“委派”按钮，并授予默认管理员角色；ID从现有最大值后连续分配2个，MySQL 5.7脚本每条插入语句只读取一次临时表。其他租户同步应用菜单后按需授权。新库全量脚本已包含，不执行增量。

转办会将待办交由所选同租户有效用户继续办理；委派由受托人先处理，按 Warm-Flow 1.8.9 的委派语义，受托人办理后任务回到委派人继续办理。用户目录仅返回当前租户启用用户，并排除当前操作人；服务端仍会在事务内重新校验目标用户和待办权限。

### 审批中心旧脚本出现1137错误时

旧版 `20261019_flow_inbox`、`20261019_flow_task_actions` 曾在同一条 `UNION ALL` 语句中重复读取临时表，MySQL会报 `Can't reopen table`。修正版拆成逐条 `INSERT ... SELECT`，保留同一临时表中的起始ID和父子关系；MySQL/PostgreSQL增量与全量脚本均已同步。

如果客户端在第一条菜单INSERT报错后立即停止、没有继续执行，且仍在同一数据库连接：临时表已创建，但报错的整条INSERT没有插入菜单。直接从修正版脚本的第一条 `INSERT INTO upm_permission` 开始执行到末尾，不要重复执行开头的 `CREATE TEMPORARY TABLE`。

如果客户端继续执行了后续语句，或者已断开连接，不要盲目重跑整份脚本。先检查模板租户中三个页面及五个按钮是否存在，并核对脚本末尾五个索引。临时表已消失且本次菜单/按钮均不存在时，可重新执行创建临时表及插入、授权部分；索引只执行尚不存在的语句。存在部分菜单或授权时先核对已生效范围，不要重新计算起始ID或删除既有菜单后重跑。

```sql
SELECT id, parent_id, component, permission_code
FROM upm_permission
WHERE tenant_id = 1
  AND (component IN ('flow/todo/index', 'flow/done/index', 'flow/started/index')
       OR permission_code IN ('flow:task:todo', 'flow:task:done', 'flow:instance:mine',
                              'flow:task:pass', 'flow:task:reject'));

SHOW INDEX FROM flow_instance WHERE Key_name = 'idx_flow_instance_mine';
SHOW INDEX FROM flow_his_task WHERE Key_name IN ('idx_flow_history_approver', 'idx_flow_history_instance');
SHOW INDEX FROM flow_task WHERE Key_name = 'idx_flow_task_instance';
SHOW INDEX FROM flow_user WHERE Key_name = 'idx_flow_user_candidate';
```

### MySQL 5.7 在旧版 ROW_NUMBER 语句处失败时

MySQL 脚本已改为兼容 5.7 的关联计数，不再使用窗口函数。**不要从头重跑**：前面的建表、加列和数据更新可能已经生效。以下续执行说明仅适用于旧脚本在创建 `migration_application_menu` 临时表时失败、尚未成功插入任何应用管理菜单的情况。

停写、备份后，先执行只读检查：

```sql
-- 应为0：前半段已为所有租户创建内置应用。
SELECT COUNT(*) AS missing_builtin_application
FROM upm_tenant t
LEFT JOIN upm_application a ON a.id = t.id AND a.tenant_id = t.id
    AND a.code = 'infra' AND a.deleted = 0
WHERE a.id IS NULL;

-- 应为0：原菜单已关联对应租户的内置应用。
SELECT COUNT(*) AS unmapped_permission
FROM upm_permission WHERE app_id IS NULL OR app_id <> tenant_id;

-- 必须为0才可按下述位置续执行；含已删除记录，避免重复创建。
SELECT COUNT(*) AS existing_application_permission
FROM upm_permission
WHERE component = 'system/application/index'
   OR permission_code LIKE 'system:application:%';

-- 客户端可能在报错后继续执行了结尾的索引语句。
SHOW INDEX FROM upm_permission WHERE Key_name = 'idx_permission_app_device';
```

前三项都为 0 时，在新的数据库连接中，从修订后的 MySQL 脚本 `CREATE TEMPORARY TABLE migration_application_menu AS` 开始，按顺序执行剩余语句。临时表创建、菜单插入、角色授权和临时表删除必须使用同一连接。

如果索引检查已有结果，跳过最后的 `CREATE INDEX idx_permission_app_device ...`；`MODIFY COLUMN app_id BIGINT NOT NULL` 可在字段已为非空时执行。任一计数不为 0，先核对实际执行到哪一步，不要继续插入，也不要删除现有记录后重跑。

### 迁移完成后的检查

Flow 脚本执行后，应存在 `flow_definition`、`flow_node`、`flow_skip`、`flow_instance`、`flow_task`、`flow_his_task`、`flow_user` 七张表；不要因为官方包中存在可选的表单 Mapper，就手工推测并补建 `flow_form`。表结构以 1.8.9 官方 SQL 为准。

```sql
-- 应为0：菜单所属应用与租户必须匹配。
SELECT COUNT(*) FROM upm_permission p
LEFT JOIN upm_application a ON a.id = p.app_id AND a.tenant_id = p.tenant_id
WHERE a.id IS NULL;

-- 每个未删除租户应有一个启用、不可操作的infra应用。
SELECT t.id, a.id, a.operable, a.usable FROM upm_tenant t
LEFT JOIN upm_application a ON a.tenant_id = t.id AND a.code = 'infra' AND a.deleted = 0
WHERE t.deleted = 0;

-- 每个未删除租户应有一个第三方认证菜单及四个按钮。
SELECT t.id, COUNT(p.id) AS permission_count FROM upm_tenant t
LEFT JOIN upm_permission p ON p.tenant_id = t.id
    AND (p.component = 'system/third-auth/index'
         OR p.permission_code LIKE 'system:thirdAuth:%')
    AND p.deleted = 0
WHERE t.deleted = 0
GROUP BY t.id;
```

## 行为及接入边界

### 20261028：短链及系统调用凭证

- 在已有库备份、停写后执行对应 `20261028_shortlink.mysql.sql` 或 `20261028_shortlink.postgres.sql`。MySQL 5.7 支持；脚本中的临时表和后续菜单语句必须在同一个连接执行。
- 执行前确认租户 1 中存在且仅存在一个 `infra` 应用及一个该应用下 `system` 顶级菜单，并检查不存在 `system:api-credential:%`、`shortlink:%` 权限和 `shortlink` 顶级菜单。菜单使用现有最大 ID 之后的连续区间，迁移期间不能写入菜单。
- 可先执行以下检查；第一项必须为 1，第二项必须为 0：

  ```sql
  SELECT COUNT(*) AS system_root_count
  FROM upm_permission p JOIN upm_application a ON a.id = p.app_id
  WHERE p.tenant_id = 1 AND p.parent_id = 0 AND p.menu_url = 'system'
    AND p.device = 'web' AND p.deleted = 0
    AND a.tenant_id = 1 AND a.code = 'infra' AND a.deleted = 0;

  SELECT COUNT(*) AS existing_menu_count FROM upm_permission
  WHERE tenant_id = 1 AND deleted = 0
    AND (permission_code LIKE 'system:api-credential:%'
      OR permission_code LIKE 'shortlink:%'
      OR (parent_id = 0 AND menu_url = 'shortlink'));
  ```

- 建表语句允许完整建表后重跑，但不会修复已存在表的缺列或错误索引；菜单插入不是幂等的。如果中途失败，先核对已创建表、菜单及角色关联，再从未执行的部分继续，不能直接重跑整段。
- 完成后检查两张 `upm_api_credential*` 表、六张 `shortlink_*` 表和模板租户菜单；为已有租户执行菜单同步并检查角色授权。详细配置见 `doc/shortlink/README.md`。

### 20261028：短码打散

- 已执行 `20261028_shortlink` 的数据库，备份并停止短链创建后执行对应的 `20261028_shortlink_scramble` 增量；新库的全量脚本已包含这两列，不再执行增量。
- MySQL 5.7 需要先检查字段，若其中一列已经存在，只执行缺失列对应的 `ALTER TABLE`，不要重复执行：

  ```sql
  SELECT column_name, column_type, column_default
  FROM information_schema.columns
  WHERE table_schema = DATABASE() AND table_name = 'shortlink_namespace'
    AND column_name IN ('code_algorithm', 'code_key_cipher');
  ```

- 已有路径默认为 `SEQUENTIAL`，不更换映射、不删除历史短链；新建自动路径使用 `FF1_V1`。不能在原路径直接切换算法或重置密钥，否则可能与旧短码冲突。配置独立的 `SHORTLINK_MASTER_KEY` 后才能创建或使用新打散路径。

### 20261028：短链批次

- 已安装短链模块的数据库执行 `20261028_shortlink_batch` 对应数据库的增量脚本；全量新库无需执行。MySQL 5.7 重跑前先检查 `shortlink_link` 的 `batch_id`、`business_id`、`idx_shortlink_link_batch`，部分成功时只执行缺失的 ALTER。
- 核验 `shortlink_batch` 已创建，且包含 `(tenant_id, config_id, batch_id)` 唯一约束；批次记录不得删除，否则重试无法正确判断。

- 新建应用只创建空应用，不复制菜单；编码在租户内唯一且不可修改。
- 新建租户复制租户 1 所有未删除应用、设备端、菜单按钮，包括停用记录；重新生成 ID，记录菜单模板来源并重建父子关系。只创建租户管理员，不再为每个租户创建平台管理员。
- 租户 1 的平台管理员可以在租户管理中预览并同步后续应用菜单变化。应用按不可变编码对应，菜单按模板来源对应；租户自建菜单不受影响，租户管理员的平台菜单授权与模板保持一致。
- 菜单新增、编辑必须提交 `appId`；查询的 `appId` 用于管理范围，不能改变接口鉴权应用。
- 角色权限单范围接口增加必填 `appId`；批量接口 `/role/bindPermissions` 接收 `{roleId, scopes: [{roleId, appId, device, permissionIdList}]}`，仅替换明确提交的范围。空列表表示清空该范围；未提交范围保持原样。
- 接口权限以服务端 `upm.application-code` 配置为准，默认 `infra`，设备端来自登录态。应用被停用后，该应用对应服务的受保护请求被拦截。不要让客户端 header 或查询参数设置此配置。
- 权限读取不再复用旧的跨应用权限编码缓存，菜单/按钮变化直接从当前授权查询读取。此轮以正确隔离为先，不额外引入缓存失效体系。
- SSO 使用 Sa-Token 模式三。独立业务服务不共享 UPM Redis，通过签名校验一次性 ticket 后签发自己的业务 token；详细流程与安全边界见 `doc/upm/SSO.md`。
- 第三方认证配置按租户隔离，Client Secret第一阶段明文存储但不会通过查询接口返回；新租户只复制平台占位配置，不复制任何连接凭据且默认停用。详细边界见 `doc/upm/THIRD_AUTH.md`。
- 账号密码登录风控按租户配置，失败次数和临时锁定状态保存在Redis。策略记录不存在时不限制；新租户默认创建“10分钟内失败3次、锁定10分钟”的策略，钉钉和SSO登录不参与计数。
- 具备 `system:user:unlock` 权限的管理员可在用户管理中清除指定用户的临时锁定和失败次数；操作仍受租户隔离和用户数据范围约束。
- 具备 `system:user:batch:add` 权限的管理员可一次新增最多500个用户；未通过账号、关联数据或部门数据权限校验的行不会写入。
- 租户上下文会校验登录用户：普通用户只能访问自身租户，租户 1 的平台管理员可显式选择其他租户。`/user/current` 始终返回用户自己的租户信息。

## 回退

保留部署前备份。新租户/新应用产生数据后，不应直接删除应用列回退；停止写入后恢复配套数据库备份及前后端版本。迁移脚本自身不删除原有业务数据。

## 字段权限迁移（20261126）

已有库停止写入、备份后执行 `20261126_field_permission_mysql.sql` 或 `20261126_field_permission_postgres.sql`。新库只执行全量脚本。迁移新增 `upm_field`、`upm_role_field`、角色字段权限按钮及管理员按钮关联，登记各租户system:user资源的手机号和邮箱，并删除未启用的旧 `upm_role_column` 表。字段默认完整可见，角色只保存部分隐藏或完全隐藏的限制。已执行过旧版字段权限脚本且没有需要保留的配置时，先删除 `upm_role_field` 和 `upm_field`，再执行此脚本。

脚本按现有最大ID分配新记录，可重复执行但不能在执行期间并发写入；已存在表的结构不会被自动修复，MySQL部分失败后需先核验实际结构、目录及菜单。重新登录刷新按钮权限，具体规则、核验查询及业务接入见[字段权限说明](../../doc/upm/FIELD_PERMISSION.md)。

字段目录使用普通组合索引；未删除资源字段的去重由同步事务中的租户行锁和当前读检查完成，删除后重新登记生成新ID并重新授权。角色字段授权表采用物理删除，仅保留关联和策略字段，唯一约束保留；取消授权后重新添加不会与历史记录冲突。无需额外执行索引调整脚本。

## Notice站内消息与邮件（20261127）

执行 `20261127_notice.mysql.sql` 或 `20261127_notice.postgres.sql`，新增7张表、infra应用通知中心菜单和管理员授权。已执行过旧版 Notice 脚本的开发库可重跑同一文件补齐 `notice_mail_config_grant` 和 `notice:mail-config:grant`。执行前备份、停止写入，部分失败须核验结构后补齐。新库只执行全量脚本。执行后重新登录刷新菜单，再配置 `notice.task.enabled=true`。邮件需额外配置 SMTP 和 `notice.secret-key`。核验步骤见 [Notice接入说明](../../doc/notice/README.md)。

## 双因素认证（20261216）

已有库停服备份后执行 [MySQL](20261216_user_mfa.mysql.sql) 或 [PostgreSQL](20261216_user_mfa.postgres.sql)。新库只执行全量脚本。依赖已存在的租户登录策略表和管理端解除登录锁定按钮。可重复执行补齐缺失列、表和按钮，已存在的错误字段类型需人工核验。其他已有租户同步应用菜单后授权，详见[双因素认证](../../doc/upm/MFA.md)。

```sql
SELECT mfa_policy, mfa_max_failures, mfa_lock_minutes FROM upm_tenant_login_policy LIMIT 1;
SELECT tenant_id, user_id, bind_time FROM upm_user_mfa LIMIT 1;
SELECT id, parent_id FROM upm_permission
WHERE tenant_id = 1 AND permission_code = 'system:user:mfa:reset' AND deleted = 0;
```

前两条查询可返回空结果，最后一条应返回用户管理下的一个按钮。若缺失，核对租户 1 的 infra 应用和 `system:user:unlock` 按钮后重跑。

## 文件服务（20261223）

已有 1.2.1 库先备份、停止写入，按数据库类型执行 [MySQL](20261223_file.mysql.sql) 或 [PostgreSQL](20261223_file.postgres.sql)。新库只执行对应全量脚本。依赖已有的 infra 应用、菜单、角色和调用凭证。独立宿主只需要文件表和索引，可在第一条菜单分配语句前停止。

存量同名表不会自动修复，部分执行失败时先核对七张表的字段、主键和索引，修复差异后再重跑。菜单和管理员授权按现有记录补缺。执行结束后重新登录，配置平台及上传规则，见[文件服务](../../doc/file/README.md)。

```sql
SELECT tenant_id, permission_name, permission_code, component
FROM upm_permission
WHERE deleted = 0 AND device = 'web'
  AND (permission_code LIKE 'file:%' OR (menu_url = 'file' AND permission_type = 0))
ORDER BY tenant_id, id;

SELECT tenant_id, COUNT(*) FROM file_config
WHERE deleted = 0 AND usable = 1 AND is_default = 1
GROUP BY tenant_id HAVING COUNT(*) > 1;
```

每个 infra 应用预期 1 个目录、4 个页面、12 个按钮。第二个查询应返回空结果。

### 20261224 文件预览与分享

已执行 20261223 文件脚本的库只需备份、停写后执行 [MySQL](20261224_file_access.mysql.sql) 或 [PostgreSQL](20261224_file_access.postgres.sql)。从 1.2.1 升级依次执行 20261223_file 和 20261224_file_access。新库只执行全量。独立宿主跳过「UPM 分享权限开始」到「UPM 分享权限结束」之间的内容。

存量平台默认 PRIVATE。脚本按列名和已有按钮、授权补缺，可在核对部分执行结果后重跑。重新登录后管理员可见分享操作。执行上面的菜单查询应多出一个 `file:list:share`，每个 infra 应用共 13 个文件按钮。用以下语句检查平台设置。

```sql
SELECT id, tenant_id, access_mode FROM file_platform_config;
```

**已执行旧版 20261224_file_access 的库**，备份、停写后只需从同一脚本末尾的 `-- 本地文件公开访问` 注释开始执行至文件结束。脚本补充 `file_info.public_code` 和全局唯一索引 `uk_file_info_public_code`，更新平台访问方式的字段注释，不改变已有访问方式。可按列名和索引名补缺重跑。

在数据库中核对列为可空 VARCHAR(36)、索引为单列唯一索引。历史文件首次公开分享前该列为空。以下查询应无结果。

```sql
SELECT public_code, COUNT(*) FROM file_info
WHERE public_code IS NOT NULL GROUP BY public_code HAVING COUNT(*) > 1;
```

## 用户状态分类

升级前停止写入并备份，按数据库选择 [MySQL](20261225_user_status.mysql.sql) 或 [PostgreSQL](20261225_user_status.postgres.sql)。脚本可重跑，已存在的列会跳过，历史不可用用户统一补为停用。核对三个新增字段及下列查询结果（应为零），再同步部署前后端。

```sql
SELECT COUNT(*) FROM upm_user WHERE usable = 0 AND disable_type IS NULL;
```

## 钉钉组织同步

完成用户状态分类后，先检查同一身份是否绑定多个用户。下列查询必须无结果，否则先核实原绑定归属，不能任意删除记录。

```sql
SELECT tenant_id, platform, union_id, COUNT(*) FROM upm_user_third
WHERE union_id IS NOT NULL AND union_id <> ''
GROUP BY tenant_id, platform, union_id HAVING COUNT(*) > 1;
```

停写并备份后选择 [MySQL](20261225_org_sync.mysql.sql) 或 [PostgreSQL](20261225_org_sync.postgres.sql)。脚本补齐第三方配置列、绑定唯一索引、组织映射、同步日志和管理员权限。若执行中断，检查同名索引及表的结构，修复后可重复执行。空库只执行全量脚本。

```sql
SELECT tenant_id, platform, sync_enabled, external_org_id FROM upm_third_auth_config;
SELECT COUNT(*) FROM upm_org_sync_mapping;
SELECT COUNT(*) FROM upm_org_sync_log;
SELECT tenant_id, COUNT(*) FROM upm_permission
WHERE permission_code='system:thirdAuth:sync' AND deleted=0 GROUP BY tenant_id;
```

首次迁移应默认关闭同步，已有 infra 第三方认证菜单的租户应各有一个同步按钮。重新登录后按[使用说明](../../doc/upm/ORG_SYNC.md)配置。
