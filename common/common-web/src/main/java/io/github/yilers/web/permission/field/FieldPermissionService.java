package io.github.yilers.web.permission.field;

import io.github.yilers.api.permission.field.FieldAccess;
import io.github.yilers.api.permission.field.FieldOperation;
import io.github.yilers.api.permission.field.FieldPermissionProvider;
import io.github.yilers.api.permission.field.FieldViewMode;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.web.i18n.CommonMessage;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.RequestAttributes;

import java.util.Map;

/** 字段策略公共入口；单次HTTP请求批量读取一次策略，不修改响应对象或共享缓存。 */
@Component
@RequiredArgsConstructor
public class FieldPermissionService {
    private final ObjectProvider<FieldPermissionProvider> fieldPermissionProvider;

    /** 只在当前请求内复用，用户或租户发生改变时不会复用之前的策略。 */
    @SuppressWarnings("unchecked")
    public Map<String, FieldAccess> getPermissions() {
        var attributes = org.springframework.web.context.request.RequestContextHolder.getRequestAttributes();
        String key = getClass().getName() + ":" + RequestContextHolder.getTenantId() + ":" + RequestContextHolder.getUserId();
        if (attributes != null) {
            Object cached = attributes.getAttribute(key, RequestAttributes.SCOPE_REQUEST);
            if (cached != null) {
                return (Map<String, FieldAccess>) cached;
            }
        }
        var provider = fieldPermissionProvider.getIfAvailable();
        Map<String, FieldAccess> result = provider == null ? Map.of() : Map.copyOf(provider.currentAccess());
        if (attributes != null) {
            attributes.setAttribute(key, result, RequestAttributes.SCOPE_REQUEST);
        }
        return result;
    }

    /** 读取单个字段策略。宿主未接入 Provider 时隐藏，已接入且未配置限制时完整可见。 */
    public FieldAccess getPermission(String key) {
        var access = getPermissions().get(key);
        if (access != null) {
            return access;
        }
        return fieldPermissionProvider.getIfAvailable() == null ? FieldAccess.HIDDEN : FieldAccess.FULL;
    }

    /** 仅完整可见的字段允许查询、排序或写入。 */
    public boolean hasPermission(String key) {
        return getPermission(key).viewMode() == FieldViewMode.FULL;
    }

    /** 校验字段完整访问权限。 */
    public void checkPermission(String key, String label) {
        checkPermission(key, label, FieldOperation.ACCESS);
    }

    /** 各场景共用完整可见规则，保留查询与写入各自的错误提示。 */
    public void checkPermission(String key, String label, FieldOperation operation) {
        if (!hasPermission(key)) {
            var message = switch (operation) {
                case ACCESS -> CommonMessage.FIELD_ACCESS_FORBIDDEN;
                case QUERY -> CommonMessage.FIELD_QUERY_FORBIDDEN;
                case UPDATE -> CommonMessage.FIELD_WRITE_FORBIDDEN;
            };
            throw new CommonException(message, label);
        }
    }

    /** 识别 DTO 的 JSON 属性是否出现，用于区分省略与显式清空。 */
    public static boolean wasSubmitted(Object dto, String propertyName) {
        var input = FieldPermissionRequestAdvice.currentInput();
        return input != null && input.contains(dto, propertyName);
    }
}
