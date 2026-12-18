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

## 业务代码如何判断权限

注入 `RowPermissionService` 和 `FieldPermissionService`。需要查看范围或打码规则时用 `getPermission`，需要按权限分支处理时用 `hasPermission`，没有权限就应停止操作时用 `checkPermission`。同一处判断选一种即可。

| 操作 | 行权限 | 列权限 |
| --- | --- | --- |
| 获取策略 | `rowPermissionService.getPermission(userId)` 返回 `RowScope` | `fieldPermissionService.getPermission(key)` 返回 `FieldAccess` |
| 判断是否允许 | `rowPermissionService.hasPermission(userId, deptId, ownerId)` | `fieldPermissionService.hasPermission(key)` |
| 拒绝越权操作 | `rowPermissionService.checkPermission(userId, deptId, ownerId)` | `fieldPermissionService.checkPermission(key, label)` |

行权限的 `hasPermission` 和 `checkPermission` 省略第三个参数时只检查部门。校验已有记录时，原部门和归属人均取自数据库。

列权限使用当前登录人的策略。只有完整可见的字段才允许用于筛选、排序或写入。要区分打码和隐藏，读取 `getPermission(key).viewMode()`。批量查看已配置的限制用 `fieldPermissionService.getPermissions()`，判断单个字段请使用单字段方法，避免自行推断缺少 Provider 时的默认策略。

```java
// 内部服务更新客户资料，先校验原记录，再校验本次实际提交的字段。
rowPermissionService.checkPermission(userId, customer.getDeptId(), customer.getCreateId());
if (phoneSubmitted) {
    fieldPermissionService.checkPermission("business:customer:phone", "手机号", FieldOperation.UPDATE);
}
```

`FieldOperation` 位于 `io.github.yilers.api.permission.field`。省略操作类型使用通用提示，传入 `QUERY` 或 `UPDATE` 分别提示查询或写入权限不足。Provider 接口和已有注解的用法保持不变。

## 行权限怎么算

从已验证的登录态恢复 `RequestContextHolder` 中的用户 ID 和租户 ID，处理完请求后清理上下文。业务方注册一个 `RowPermissionProvider` Bean，由它根据用户和资源计算范围。Provider 可以查本地角色、部门，也可以通过业务方接入的远程服务获取策略。

| Provider 返回值 | 生效范围 | 原 UPM 接口的 `List<Long>` 表示 |
| --- | --- | --- |
| `RowScope.ALL` | 本次业务允许访问的全部记录，继续遵守租户和其他业务条件 | `null` |
| `RowScope.SELF` | 当前用户拥有的记录，归属列由业务指定 | `[-1]` |
| `RowScope.departments(ids)` | 指定部门集合，可表示本部门、本部门及以下或自定义部门 | 部门 ID 列表 |
| `RowScope.NONE` | 无可访问记录。空部门集合也会转换成此值 | 空列表 |

例如一个 OA 服务只允许用户查看自己的申请，有额外权限时可以查看全部。下面的 `LeavePermissionService` 由 OA 实现，负责查询自己的业务权限。请假接口仍分别校验列表和修改权限。

```java
@Bean
RowPermissionProvider oaRowPermissionProvider(LeavePermissionService leavePermissionService) {
    return (userId, resourceCode) -> leavePermissionService.canAccessAll(userId, resourceCode)
            ? RowScope.ALL : RowScope.SELF;
}
```

`rowPermissionService.getPermission(userId, resourceCode)` 可显式指定资源。省略资源编码或传 `null` 时，在 MVC 请求中优先使用匹配到的路由模板，例如 `/leave/{id}`；非 HTTP 调用未指定资源时，由 Provider 使用默认范围。缺少可信用户或 Provider 时，公共服务返回 `NONE`；Provider 计算失败时应返回 `NONE` 或抛出异常。UPM 的 `findDataScopeByUserId` 仍保留旧列表格式，新代码可以直接使用 `RowScope`。

## 查询时让 MyBatis-Plus 添加范围

在宿主的 `MybatisPlusInterceptor` 中注册行权限，通常放在租户拦截器之后、分页拦截器之前。宿主还没有该拦截器时，可以定义一个 Bean 并在其中注册。

```java
interceptor.addInnerInterceptor(new DataPermissionInterceptor(rowPermissionSqlHandler));
```

需要过滤的 Mapper 方法使用 `@DataPermission(tableName = "business_order", deptField = "dept_id", userField = "create_id")`。联表 SQL 仍填写真实表名，拦截器会使用 SQL 中的表别名。`userField` 可以按业务填写创建人、申请人或负责人的列名。`columnName` 与 `columnValue` 的 SpEL 规则可用于自定义查询范围。`checkPermission` 和 `getPermission` 使用 Provider 的行范围，自定义 SpEL 条件需要由写入业务显式复用或检查。

`@DataPermissionResource` 用于标记 UPM 中可配置用户级数据范围的接口。记录使用 Spring 匹配的路由模板，包含路径参数的接口按 `/user/{id}` 保存。

### 自定义 SpEL 查询范围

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

联表过滤仍受MyBatis Plus解析器支持范围约束：现有回归测试覆盖普通 `INNER JOIN`、`LEFT JOIN` 和同表多别名；无ON条件的 `CROSS JOIN` 在当前插件中可能漏处理部分关联表，不应直接用于受保护查询，需改用经过验证的关联写法或单独补充权限条件并验证。

## 先查原记录再更新

以只提交 `id` 和 `name` 的改名接口为例：

1. 校验修改接口的业务权限，以 `id` 查询当前租户的原记录，查不到就拒绝。
2. 调用 `rowPermissionService.checkPermission(currentUserId, originalDeptId, originalOwnerId)`。当前用户取自服务端登录态，原部门和原归属人取自数据库；如果列表的 `userField` 是 `create_id`，这里就传原记录的创建人 ID。
3. 校验通过后只修改 `name`，再调用 `updateById` 并检查更新结果。查询 Mapper 的行范围不会被普通 `updateById` 自动继承。原记录的归属可能并发变化时，使用乐观锁或在更新 SQL 中同时限制行范围。

`checkPermission(userId, deptId, ownerId)` 支持仅本人和部门集合。`checkPermission(userId, deptId)` 用于按部门授权的业务以及校验新增记录的目标部门。仅本人范围可以匹配自己的记录，不能据此操作整个部门。修改还涉及转部门时，先校验原记录，再校验新部门。现有 UPM 用户编辑按部门管理规则执行，检查原部门和变化后的目标部门。

## 在 Mapper XML 中使用 `RowScope`

手写分页查询或更新时，可以在业务层先调用 `rowPermissionService.getPermission(currentUserId)`，然后把范围和当前用户 ID 作为 Mapper 参数。下面的更新只允许修改名称；`tenantId` 由服务端认证上下文提供。项目已经用租户拦截器统一添加租户条件时，沿用宿主的租户隔离方式。

```java
int updateNameWithinScope(@Param("id") Long id, @Param("name") String name,
                          @Param("tenantId") Long tenantId, @Param("userId") Long userId,
                          @Param("scope") RowScope scope);
```

```xml
<update id="updateNameWithinScope">
    UPDATE business_order
    SET name = #{name}
    WHERE id = #{id} AND tenant_id = #{tenantId} AND deleted = 0
    <choose>
        <when test="scope != null and scope.kind().name() == 'ALL'">
            AND 1 = 1
        </when>
        <when test="scope != null and scope.kind().name() == 'SELF'">
            AND create_id = #{userId}
        </when>
        <when test="scope != null and scope.kind().name() == 'DEPARTMENTS'">
            AND dept_id IN
            <foreach collection="scope.departmentIds()" item="deptId" open="(" separator="," close=")">
                #{deptId}
            </foreach>
        </when>
        <otherwise>
            AND 1 = 0
        </otherwise>
    </choose>
</update>
```

预期修改一条记录时，检查影响行数。返回 `0` 时，按业务的未找到、不可操作或更新冲突规则处理。如果驱动按实际变化计数，提交相同值也可能返回 `0`，由业务决定如何处理无变化的请求。查询也可复用同样的条件，联表时按实际别名限定字段。范围、用户 ID 和租户 ID 由后端生成，SQL 值使用 `#{}` 绑定。对同一条 SQL，用 XML 显式追加这组行范围后，可以省去重复执行同一规则的 `@DataPermission`。

## 列权限

注册一个 `FieldPermissionProvider`，返回当前调用方的字段策略。空策略表示没有字段限制，查策略失败时应抛出异常。Jackson 根据响应 VO 上的 `@FieldPermission` 控制输出；MVC 在读取 JSON 请求 DTO 时按同一注解检查实际提交的字段。完整可见的字段依照业务权限更新；打码或隐藏字段一旦出现在请求中就拒绝。省略可选字段时，更新业务保留原值。必填校验继续按 DTO 的约束执行。

### 示例：客服能改客户姓名，手机号只显示部分

**1. 在响应 VO 和修改 DTO 上声明同一个字段编码。** 查询接口返回 `CustomerResponse`，`POST /customers/update` 接收 `@Valid @RequestBody CustomerUpdateRequest`，并校验 `business:customer:edit` 接口权限。手机号可选，姓名必填。

```java
public record CustomerResponse(Long id, String name,
        @FieldPermission(resource = "business:customer", resourceName = "客户资料",
                field = "phone", fieldName = "手机号")
        String phone) { }

public record CustomerUpdateRequest(@NotNull Long id, @NotBlank String name,
        @FieldPermission(resource = "business:customer", resourceName = "客户资料",
                field = "phone", fieldName = "手机号")
        @Pattern(regexp = "[0-9]{11}") String phone) { }
```

**2. 提供当前人的字段策略。** 使用本地 UPM 时，把 VO 和 DTO 登记到 `FieldDefinitionProvider`，再在角色管理里配置「客户资料 / 手机号」。独立服务可以用下面的方式实现 Provider。示例中的 `CustomerRoleService` 由业务实现，负责查询当前租户的有效角色，查询异常直接向上抛出。

```java
@Bean
FieldPermissionProvider customerFieldPermissionProvider(CustomerRoleService customerRoleService) {
    return () -> {
        Long userId = RequestContextHolder.getUserId();
        Long tenantId = RequestContextHolder.getTenantId();
        String phoneKey = "business:customer:phone";
        if (userId == null || tenantId == null) {
            return Map.of(phoneKey, FieldAccess.HIDDEN);
        }
        var roles = customerRoleService.findActiveRoleCodes(tenantId, userId);
        if (roles.contains("customerPhoneHidden")) {
            return Map.of(phoneKey, FieldAccess.HIDDEN);
        }
        if (roles.contains("customerPhoneMasked")) {
            var rule = new FieldMaskRule(FieldMaskRule.Mode.FROM_START, 4, 7, null);
            return Map.of(phoneKey, new FieldAccess(FieldViewMode.MASKED, List.of(rule)));
        }
        return Map.of();
    };
}
```

示例中，未限制手机号的角色完整可见，同时拥有打码和隐藏角色的人完全隐藏。独立服务有多个打码规则时，可以用 `FieldAccess.restrict` 合并；UPM 的 Provider 已负责按角色合并。

**3. 按实际提交的字段更新。** 假设客服有编辑权限，原手机号为 `13812345678`，查询返回 `138****5678`。表单可以展示打码值，保存姓名时发送下面的 JSON，省略 `phone`。

```json
{"id":"42","name":"王小明"}
```

| 请求里的 `phone` | 打码或隐藏用户 | 完整可见且有接口编辑权限的用户 |
| --- | --- | --- |
| 没有该 key | 保留原手机号，可以修改姓名 | 保留原手机号，可以修改姓名 |
| `"138****5678"` | 请求体校验拒绝 | 由手机号格式校验拒绝 |
| 真实号码 | 请求体校验拒绝 | 格式和其他业务校验通过后更新 |
| `null` | 请求体校验拒绝 | 允许清空的接口可以显式清空 |

业务层先按 `id` 读取原记录，再用 `rowPermissionService.checkPermission` 检查原部门和归属人。姓名按正常业务逻辑更新。手机号只在 `FieldPermissionService.wasSubmitted(request, "phone")` 为 `true` 时写入；显式清空用 Wrapper 的 `set` 写入 `null`。如果把手机号改成必填，打码或隐藏用户即使省略 `phone`，也会卡在 DTO 的必填校验。

手写更新 SQL 也先经过这套请求 DTO 校验。对于内部 Service 或非 JSON 写入入口，应针对实际提交的受保护字段显式调用 `fieldPermissionService.checkPermission(key, label, FieldOperation.UPDATE)`。按手机号筛选或排序时，调用 `fieldPermissionService.checkPermission("business:customer:phone", "手机号", FieldOperation.QUERY)`。UPM 的目录登记、角色配置和批量请求用法见 [字段权限](../upm/FIELD_PERMISSION.md)。
