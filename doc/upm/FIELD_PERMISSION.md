# 字段权限

字段权限控制业务字段的显示和写回。用户新增、修改的权限继续由业务接口校验，行范围决定可操作的记录。用户管理以手机号、邮箱为例，个人中心继续使用本人资料的规则。

## 配置规则

角色管理中的「字段权限」按业务资源分组。一个租户内用 `resource:field` 唯一标识字段。`upm_field` 保存字段名称和编码，`upm_role_field` 保存角色对字段的限制。

| 角色配置 | 查询响应 | 新增、修改请求 |
| --- | --- | --- |
| 完整可见（默认） | 返回原值 | 有业务接口权限即可提交 |
| 部分隐藏 | 返回打码值 | 不能提交该字段，包括打码值和显式 `null` |
| 完全隐藏 | 省略字段 | 不能提交该字段 |

多个启用角色取更严格的限制。没有配置的角色不参与合并，完全隐藏优先，多个打码规则遮盖的位置取并集。恢复完整可见会删除本角色的限制记录；其他角色的限制仍然生效。内置管理员可以管理字段限制，管理员自己的数据返回也按实际角色限制计算。

部分隐藏支持三种方式：隐藏中间指定位数、从前往后指定起止位、从后往前指定起止位。位置从 1 开始，包含起止位。例如对 `13812345678` 从前第 4 到第 7 位遮盖，得到 `138****5678`。位置超出实际值的长度时，返回全打码值。

## 业务接入

在响应 VO 和新增、修改请求 DTO 的字段或访问器上声明同一个注解：

```java
@FieldPermission(resource = "system:user", resourceName = "用户资料",
        field = "phone", fieldName = "手机号")
private String phone;
```

注解只声明资源和字段身份。不同的列表、详情和写入 DTO 可共用同一个编码。批量 JSON 请求把注解放在每条记录的 DTO 上。注册 `FieldDefinitionProvider` 供角色页面同步字段目录：

```java
@Bean
public FieldDefinitionProvider businessFieldDefinitions() {
    return () -> Stream.of(BusinessResponse.class, BusinessRequest.class)
            .flatMap(type -> FieldDefinition.fromType(type).stream()).distinct().toList();
}
```

Spring MVC 使用配置好的 Jackson 3 读取 JSON 时，会记录实际提交的受保护字段，并统一检查写入权限。字段省略由更新业务保留原值，显式 `null` 仍走普通校验。需要区分这两个场景时，可以调用 `FieldPermissionService.wasSubmitted(dto, "phone")`；用户编辑已为可空联系方式保留显式清空的处理。必填字段因权限而无法填写时，省略后仍按 DTO 既有规则校验。

表单可以继续提交完整的业务表单。前端在提交前移除打码和隐藏的字段，服务端独立校验。列表如果允许按敏感字段筛选、排序，使用 `fieldPermissionService.checkPermission("system:user:phone", "手机号", FieldOperation.QUERY)`，只允许完整可见的字段作为查询条件。文件导出、手写 JSON、内部 Service 调用、非 JSON 表单和自定义序列化需要在对应入口显式应用策略。独立部署接入见 [行与列数据权限接入](../common/DATA_PERMISSION.md)。

完整的 VO、DTO、独立 Provider 和编辑请求示例见[客服能改客户姓名，手机号只显示部分](../common/DATA_PERMISSION.md#示例客服能改客户姓名手机号只显示部分)。

## 数据库更新

新库使用对应的全量脚本。已有库如果执行过旧版字段权限脚本且确认没有需要保留的配置，先按 `upm_role_field`、`upm_field` 的顺序删除这两张表，再执行对应数据库的 `20261126_field_permission` 增量脚本。迁移步骤见 [增量脚本说明](../../sql/migration/README.md)。
