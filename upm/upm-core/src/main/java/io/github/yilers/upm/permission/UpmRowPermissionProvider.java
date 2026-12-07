package io.github.yilers.upm.permission;

import cn.hutool.core.util.StrUtil;
import io.github.yilers.api.permission.row.RowPermissionProvider;
import io.github.yilers.api.permission.row.RowScope;
import io.github.yilers.core.enums.DataScopeEnum;
import io.github.yilers.upm.entity.Dept;
import io.github.yilers.upm.entity.Role;
import io.github.yilers.upm.entity.UserDataScope;
import io.github.yilers.upm.mapper.UserMapper;
import io.github.yilers.upm.service.DeptService;
import io.github.yilers.upm.service.RoleDeptService;
import io.github.yilers.upm.service.UserDataScopeService;
import io.github.yilers.upm.service.UserRoleService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.HashSet;
import java.util.List;
import java.util.Set;

/** 计算 UPM 行范围，接口级用户配置优先于角色范围。 */
@Component
@RequiredArgsConstructor
public class UpmRowPermissionProvider implements RowPermissionProvider {

    private final UserMapper userMapper;
    private final DeptService deptService;
    private final RoleDeptService roleDeptService;
    private final UserRoleService userRoleService;
    private final UserDataScopeService userDataScopeService;

    @Override
    public RowScope resolve(long userId, String resourceCode) {
        if (StrUtil.isNotBlank(resourceCode)) {
            var overrides = userDataScopeService.findByUserId(userId);
            for (UserDataScope entry : overrides == null ? List.<UserDataScope>of() : overrides) {
                if (resourceCode.equals(entry.getInterfacePath())) {
                    RowScope scope = userOverride(userId, entry);
                    if (scope != null) {
                        return scope;
                    }
                    break;
                }
            }
        }
        return resolveRoles(userId, userRoleService.findRoleListByUserId(userId));
    }

    private RowScope userOverride(long userId, UserDataScope entry) {
        Integer scope = entry.getDataScope();
        if (DataScopeEnum.ALL.getValue().equals(scope)) {
            return RowScope.ALL;
        }
        if (usesOwnDepartment(scope)) {
            return RowScope.departments(ownDepartments(userId, DataScopeEnum.SELF_DEPT_AND_CHILD.getValue().equals(scope)));
        }
        if (DataScopeEnum.CUSTOM.getValue().equals(scope)) {
            return RowScope.departments(StrUtil.split(entry.getExpand(), StrUtil.COMMA)
                    .stream().map(Long::valueOf).toList());
        }
        if (DataScopeEnum.MY_SELF.getValue().equals(scope)) {
            return RowScope.SELF;
        }
        return null;
    }

    /** 合并角色部门范围，也供 SSO 使用已查出的角色计算范围。 */
    public RowScope resolveRoles(long userId, List<Role> roles) {
        if (roles == null || roles.isEmpty()) {
            return RowScope.SELF;
        }
        if (roles.stream().anyMatch(role -> DataScopeEnum.ALL.getValue().equals(role.getDataScope()))) {
            return RowScope.ALL;
        }

        // 同时拥有本部门和本部门及以下的角色时，只计算一次较大的部门范围。
        var departmentIds = new HashSet<Long>();
        boolean ownDepartment = false;
        boolean includeChildren = false;
        boolean customDepartments = false;
        for (Role role : roles) {
            Integer scope = role.getDataScope();
            if (usesOwnDepartment(scope)) {
                ownDepartment = true;
                includeChildren |= DataScopeEnum.SELF_DEPT_AND_CHILD.getValue().equals(scope);
            } else if (DataScopeEnum.CUSTOM.getValue().equals(scope)) {
                departmentIds.addAll(roleDeptService.findByRoleIdList(List.of(role.getId())));
                customDepartments = true;
            }
        }
        if (ownDepartment) {
            departmentIds.addAll(ownDepartments(userId, includeChildren));
        }
        // 兼容原有列表策略：角色未配置有效范围时仅能查看本人归属的数据。
        return ownDepartment || customDepartments ? RowScope.departments(departmentIds) : RowScope.SELF;
    }

    private boolean usesOwnDepartment(Integer scope) {
        return DataScopeEnum.SELF_DEPT.getValue().equals(scope)
                || DataScopeEnum.SELF_DEPT_AND_CHILD.getValue().equals(scope);
    }

    private Set<Long> ownDepartments(long userId, boolean includeChildren) {
        Long departmentId = userMapper.findDepartmentId(userId);
        if (departmentId == null) {
            return Set.of();
        }
        if (!includeChildren) {
            return Set.of(departmentId);
        }
        var ids = new HashSet<Long>();
        for (Dept department : deptService.findChildById(departmentId)) {
            ids.add(department.getId());
        }
        ids.add(departmentId);
        return ids;
    }
}
