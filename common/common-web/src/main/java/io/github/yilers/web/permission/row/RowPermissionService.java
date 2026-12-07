package io.github.yilers.web.permission.row;

import io.github.yilers.api.permission.row.RowPermissionProvider;
import io.github.yilers.api.permission.row.RowScope;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.web.i18n.CommonMessage;
import io.github.yilers.web.permission.DataPermissionContextHolder;
import io.github.yilers.web.permission.DataPermissionResourceResolver;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

/** 行权限执行入口，SQL 过滤和业务校验均使用宿主提供的有效范围。 */
@Component
@RequiredArgsConstructor
public class RowPermissionService {

    private final ObjectProvider<RowPermissionProvider> rowPermissionProvider;

    /** 从 MVC 匹配的路由获取资源编码；非 HTTP 调用使用宿主默认范围。 */
    public RowScope resolve(Long userId, String resourceCode) {
        var provider = rowPermissionProvider.getIfAvailable();
        if (userId == null || provider == null) {
            return RowScope.NONE;
        }
        if (resourceCode == null || resourceCode.isBlank()) {
            if (RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attributes) {
                resourceCode = DataPermissionResourceResolver.resolve(attributes.getRequest());
            }
        }
        var previous = DataPermissionContextHolder.get();
        try {
            // 查询权限配置和用户归属时，不继承外层业务 SQL 的行权限条件，避免再次进入范围计算。
            DataPermissionContextHolder.clear();
            var scope = provider.resolve(userId, resourceCode);
            if (scope == null) {
                throw new CommonException(CommonMessage.DATA_PERMISSION_INVALID);
            }
            return scope;
        } finally {
            if (previous == null) {
                DataPermissionContextHolder.clear();
            } else {
                DataPermissionContextHolder.set(previous);
            }
        }
    }

    /** 操作部门或变更目标部门时校验；仅本人范围不会授予整个部门的权限。 */
    public void checkDepartment(Long userId, Long departmentId) {
        if (!permitsDepartment(resolve(userId, null), departmentId)) {
            throw new CommonException(CommonMessage.ROW_ACCESS_FORBIDDEN);
        }
    }

    /** 按原记录的部门和归属人校验；调用方传入的数据须来自可信记录。 */
    public void checkRecord(Long userId, Long departmentId, Long ownerId) {
        var scope = resolve(userId, null);
        if (!permitsDepartment(scope, departmentId)
                && !(scope.kind() == RowScope.Kind.SELF && userId != null && userId.equals(ownerId))) {
            throw new CommonException(CommonMessage.ROW_ACCESS_FORBIDDEN);
        }
    }

    private boolean permitsDepartment(RowScope scope, Long departmentId) {
        return scope.kind() == RowScope.Kind.ALL
                || scope.kind() == RowScope.Kind.DEPARTMENTS && departmentId != null
                && scope.departmentIds().contains(departmentId);
    }
}
