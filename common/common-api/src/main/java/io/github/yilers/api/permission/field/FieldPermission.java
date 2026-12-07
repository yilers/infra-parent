package io.github.yilers.api.permission.field;

import java.lang.annotation.*;

/**
 * 在响应 VO 或请求 DTO 声明业务字段身份。
 * 资源与字段编码在租户内唯一，多个接口可复用同一编码。
 */
@Retention(RetentionPolicy.RUNTIME)
@Target({ElementType.FIELD, ElementType.METHOD, ElementType.PARAMETER})
public @interface FieldPermission {
    /** 租户内唯一的业务资源编码，例如system:user。 */
    String resource();
    /** 配置页面显示的业务资源名称。 */
    String resourceName();
    /** 资源内唯一的业务字段编码，列表和详情可以复用。 */
    String field();
    /** 配置页面显示的字段名称。 */
    String fieldName();
}
