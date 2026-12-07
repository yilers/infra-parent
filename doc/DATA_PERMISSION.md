# 行与列数据权限接入

行权限决定查询和操作的数据范围，列权限决定受保护字段的读取和写入。业务接口权限和租户隔离仍由各自的机制校验。

## 独立服务接入

依赖 `io.github.yilers:common-web`。应用如果没有扫描 `io.github.yilers.web`，可以显式导入需要的类：

```java
@Configuration(proxyBeanMethods = false)
@Import({RowPermissionService.class, RowPermissionSqlHandler.class, DataPermissionAspect.class,
        FieldPermissionService.class, FieldPermissionJacksonConfig.class, FieldPermissionRequestAdvice.class})
class BusinessDataPermissionConfig {
}
```

| 模块 | 行权限 | 列权限 |
| --- | --- | --- |
| `common-api` | `io.github.yilers.api.permission.row` | `io.github.yilers.api.permission.field` |
| `common-web` | `io.github.yilers.web.permission.row` | `io.github.yilers.web.permission.field` |

已有行权限注解及切面位于 `io.github.yilers.web.permission`。

## 行权限

1. 从已验证的登录态恢复 `RequestContextHolder` 中的用户 ID 和租户 ID，并在请求结束时清理上下文。默认规则下，Mapper SQL 会使用当前用户 ID 查询行范围。
2. 注册一个 `io.github.yilers.api.permission.row.RowPermissionProvider` Bean。`resolve(userId, resourceCode)` 返回 `RowScope.ALL`、`RowScope.SELF`、`RowScope.departments(ids)` 或 `RowScope.NONE`。MVC 请求优先使用匹配到的路由模板作为资源编码，非 HTTP 调用可显式传入编码。空部门集合表示无权访问。
3. 在宿主的 `MybatisPlusInterceptor` 中注册行权限，通常放在租户拦截器之后、分页拦截器之前。宿主还没有该拦截器时，可以定义一个 Bean 并在其中注册。

```java
interceptor.addInnerInterceptor(new DataPermissionInterceptor(rowPermissionSqlHandler));
```

4. 在需要过滤的 Mapper 方法上声明 `@DataPermission(tableName = "business_order")`。部门列和归属人列可分别用 `deptField`、`userField` 指定。已有 `columnName` 与 `columnValue` 的 SpEL 规则仍可使用，指定自定义范围后使用该规则。
5. 在写入业务中按入口校验范围。新增或调部门时用 `checkDepartment(userId, targetDeptId)`。若业务允许按归属人操作，可对数据库原记录调用 `checkRecord(userId, originalDeptId, originalOwnerId)`。同一次变更涉及原记录及目标部门时分别校验。仅本人范围不能操作整个部门，传给校验的原归属信息应从服务端加载。

缺少 Provider 或可信用户时，受默认规则保护的 SQL 和显式校验会拒绝访问。独立服务可让 Provider 读取自己的角色策略，也可以查询远程权限服务。UPM 的 Provider 仍按部门、角色和用户级接口覆盖计算范围。

## 列权限

注册一个 `FieldPermissionProvider`，返回当前调用方的字段策略。Jackson 根据响应 VO 上的 `@FieldPermission` 控制输出；MVC 请求体里的同一注解用于校验提交字段。查询条件继续使用 `FieldPermissionService.checkQuery`。字段声明及 UPM 授权页面见 [字段权限](upm/FIELD_PERMISSION.md)。
