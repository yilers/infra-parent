package io.github.yilers.upm.permission;

import io.github.yilers.api.permission.row.RowScope;
import io.github.yilers.core.enums.DataScopeEnum;
import io.github.yilers.upm.entity.Role;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.entity.UserDataScope;
import io.github.yilers.upm.service.DeptService;
import io.github.yilers.upm.service.RoleDeptService;
import io.github.yilers.upm.service.UserDataScopeService;
import io.github.yilers.upm.service.UserRoleService;
import io.github.yilers.upm.service.UserService;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.*;

class UpmRowPermissionProviderTest {

    private final UserService users = mock(UserService.class);
    private final RoleDeptService roleDepartments = mock(RoleDeptService.class);
    private final UserRoleService userRoles = mock(UserRoleService.class);
    private final UserDataScopeService overrides = mock(UserDataScopeService.class);
    private final UpmRowPermissionProvider provider = new UpmRowPermissionProvider(
            users, mock(DeptService.class), roleDepartments, userRoles, overrides);

    @Test
    void appliesOverrideOnlyToItsResource() {
        var entry = new UserDataScope();
        entry.setInterfacePath("/users/{id}");
        entry.setDataScope(DataScopeEnum.ALL.getValue());
        when(overrides.findByUserId(10L)).thenReturn(List.of(entry));

        assertEquals(RowScope.ALL, provider.resolve(10L, "/users/{id}"));
        verifyNoInteractions(userRoles);
        assertEquals(RowScope.SELF, provider.resolve(10L, "/users"));
    }

    @Test
    void combinesRoleDepartmentsAndDistinguishesEmptyCustomScope() {
        var user = new User();
        user.setDeptId(20L);
        when(users.findById(10L)).thenReturn(user);
        var ownDepartment = new Role();
        ownDepartment.setDataScope(DataScopeEnum.SELF_DEPT.getValue());
        var custom = new Role();
        custom.setId(30L);
        custom.setDataScope(DataScopeEnum.CUSTOM.getValue());
        when(roleDepartments.findByRoleIdList(List.of(30L))).thenReturn(Set.of(40L), Set.of());

        assertEquals(RowScope.departments(List.of(20L, 40L)), provider.resolveRoles(10L, List.of(ownDepartment, custom)));
        assertEquals(RowScope.NONE, provider.resolveRoles(10L, List.of(custom)));
        assertEquals(RowScope.SELF, provider.resolveRoles(10L, List.of()));
    }
}
