package io.github.yilers.web.permission.row;

import io.github.yilers.api.permission.row.RowPermissionProvider;
import io.github.yilers.api.permission.row.RowScope;
import io.github.yilers.web.exception.CommonException;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.support.StaticListableBeanFactory;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import org.springframework.web.servlet.HandlerMapping;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

class RowPermissionServiceTest {

    @Test
    void checksDepartmentRanges() {
        assertDoesNotThrow(() -> service(RowScope.ALL).checkDepartment(10L, 20L));
        var rowPermissionService = service(RowScope.departments(List.of(20L, 30L)));
        assertDoesNotThrow(() -> rowPermissionService.checkDepartment(10L, 20L));
        assertThrows(CommonException.class, () -> rowPermissionService.checkDepartment(10L, 40L));
        assertThrows(CommonException.class, () -> service(RowScope.NONE).checkDepartment(10L, 20L));
    }

    @Test
    void selfScopeAllowsOnlyOwnedRecords() {
        var rowPermissionService = service(RowScope.SELF);
        assertDoesNotThrow(() -> rowPermissionService.checkRecord(10L, 20L, 10L));
        assertThrows(CommonException.class, () -> rowPermissionService.checkRecord(10L, 20L, 11L));
        assertThrows(CommonException.class, () -> rowPermissionService.checkDepartment(10L, 20L));
    }

    @Test
    void failsClosedWithoutProviderOrCurrentUser() {
        var empty = new StaticListableBeanFactory();
        var rowPermissionService = new RowPermissionService(empty.getBeanProvider(RowPermissionProvider.class));
        assertThrows(CommonException.class, () -> rowPermissionService.checkDepartment(10L, 20L));
        assertThrows(CommonException.class, () -> service(RowScope.ALL).checkDepartment(null, 20L));
    }

    @Test
    void checksUsingTheMatchedMvcResourceTemplate() {
        var request = new MockHttpServletRequest("POST", "/users/20");
        request.setAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE, "/users/{id}");
        RequestContextHolder.setRequestAttributes(new ServletRequestAttributes(request));
        try {
            var rowPermissionService = service((userId, resource) ->
                    "/users/{id}".equals(resource) ? RowScope.departments(List.of(20L)) : RowScope.NONE);
            assertDoesNotThrow(() -> rowPermissionService.checkDepartment(10L, 20L));
            assertEquals(RowScope.NONE, rowPermissionService.resolve(10L, "/another-resource"));
        } finally {
            RequestContextHolder.resetRequestAttributes();
        }
    }

    private RowPermissionService service(RowScope scope) {
        return service((userId, resourceCode) -> scope);
    }

    private RowPermissionService service(RowPermissionProvider provider) {
        var providers = new StaticListableBeanFactory();
        providers.addBean("rowPermissionProvider", provider);
        return new RowPermissionService(providers.getBeanProvider(RowPermissionProvider.class));
    }
}
