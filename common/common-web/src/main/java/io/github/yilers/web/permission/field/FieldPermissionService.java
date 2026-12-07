package io.github.yilers.web.permission.field;

import io.github.yilers.api.permission.field.FieldAccess;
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
    public Map<String, FieldAccess> currentAccess() {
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

    public FieldAccess access(String key) {
        return currentAccess().getOrDefault(key, fieldPermissionProvider.getIfAvailable() == null ? FieldAccess.HIDDEN : FieldAccess.FULL);
    }

    /** 查询、排序也可能泄漏字段信息；受保护字段仅完整可见时允许作为条件。 */
    public void checkQuery(String key, String label) {
        if (access(key).viewMode() != FieldViewMode.FULL) {
            throw new CommonException(CommonMessage.FIELD_QUERY_FORBIDDEN, label);
        }
    }

    /** 只校验确实提交的字段；隐藏和脱敏值都不能写回。 */
    public void checkUpdate(String key, String label) {
        if (access(key).viewMode() != FieldViewMode.FULL) {
            throw new CommonException(CommonMessage.FIELD_WRITE_FORBIDDEN, label);
        }
    }

    /** 识别 DTO 的 JSON 属性是否出现，用于区分省略与显式清空。 */
    public static boolean wasSubmitted(Object dto, String propertyName) {
        var input = FieldPermissionRequestAdvice.currentInput();
        return input != null && input.contains(dto, propertyName);
    }
}
