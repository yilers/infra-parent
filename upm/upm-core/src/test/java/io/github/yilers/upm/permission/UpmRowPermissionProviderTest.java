package io.github.yilers.upm.permission;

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
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.*;

class UpmRowPermissionProviderTest {

    private final UserMapper users = mock(UserMapper.class);
    private final DeptService departments = mock(DeptService.class);
    private final RoleDeptService roleDepartments = mock(RoleDeptService.class);
    private final UserRoleService userRoles = mock(UserRoleService.class);
    private final UserDataScopeService overrides = mock(UserDataScopeService.class);
    private final UpmRowPermissionProvider provider = new UpmRowPermissionProvider(
            users, departments, roleDepartments, userRoles, overrides);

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
        when(users.findDepartmentId(10L)).thenReturn(20L);
        var ownDepartment = new Role();
        ownDepartment.setDataScope(DataScopeEnum.SELF_DEPT.getValue());
        var custom = new Role();
        custom.setId(30L);
        custom.setDataScope(DataScopeEnum.CUSTOM.getValue());
        when(roleDepartments.findByRoleIdList(List.of(30L))).thenReturn(Set.of(40L), Set.of());

        assertEquals(RowScope.departments(List.of(20L, 40L)), provider.resolveRoles(10L, List.of(ownDepartment, custom)));
        assertEquals(RowScope.NONE, provider.resolveRoles(10L, List.of(custom)));
        assertEquals(RowScope.SELF, provider.resolveRoles(10L, List.of()));
        verify(users, times(1)).findDepartmentId(10L);
        verifyNoInteractions(departments);
    }

    @Test
    void allScopeNeedsNoDepartmentQueries() {
        var custom = new Role();
        custom.setId(30L);
        custom.setDataScope(DataScopeEnum.CUSTOM.getValue());
        var all = new Role();
        all.setDataScope(DataScopeEnum.ALL.getValue());

        assertEquals(RowScope.ALL, provider.resolveRoles(10L, List.of(custom, all)));
        verifyNoInteractions(users, departments, roleDepartments);
    }

    @Test
    void expandsOwnDepartmentOnlyOnceAcrossRoles() {
        var own = new Role();
        own.setDataScope(DataScopeEnum.SELF_DEPT.getValue());
        var subtree = new Role();
        subtree.setDataScope(DataScopeEnum.SELF_DEPT_AND_CHILD.getValue());
        var child = new Dept();
        child.setId(21L);
        when(users.findDepartmentId(10L)).thenReturn(20L);
        when(departments.findChildById(20L)).thenReturn(List.of(child));

        assertEquals(RowScope.departments(List.of(20L, 21L)),
                provider.resolveRoles(10L, List.of(own, subtree, subtree)));
        verify(users, times(1)).findDepartmentId(10L);
        verify(departments, times(1)).findChildById(20L);
    }
}
