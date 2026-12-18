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

    /** 当前请求按匹配的路由取权限，非 HTTP 调用使用宿主默认范围。 */
    public RowScope getPermission(Long userId) {
        return getPermission(userId, null);
    }

    /** 显式指定业务资源，未指定时从当前请求解析。 */
    public RowScope getPermission(Long userId, String resourceCode) {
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

    /** 判断能否操作整个部门，或将记录转入该部门。仅本人范围不授予部门权限。 */
    public boolean hasPermission(Long userId, Long departmentId) {
        return hasPermission(userId, departmentId, null);
    }

    /** 判断原记录是否在权限范围内。部门和归属人须取自可信记录，归属人与查询的 userField 一致。 */
    public boolean hasPermission(Long userId, Long departmentId, Long ownerId) {
        var scope = getPermission(userId);
        return switch (scope.kind()) {
            case ALL -> true;
            case DEPARTMENTS -> departmentId != null && scope.departmentIds().contains(departmentId);
            case SELF -> userId != null && userId.equals(ownerId);
            case NONE -> false;
        };
    }

    /** 校验部门权限，不允许操作时抛出越权异常。 */
    public void checkPermission(Long userId, Long departmentId) {
        checkPermission(userId, departmentId, null);
    }

    /** 校验原记录权限，规则与 hasPermission 保持一致。 */
    public void checkPermission(Long userId, Long departmentId, Long ownerId) {
        if (!hasPermission(userId, departmentId, ownerId)) {
            throw new CommonException(CommonMessage.ROW_ACCESS_FORBIDDEN);
        }
    }
}
