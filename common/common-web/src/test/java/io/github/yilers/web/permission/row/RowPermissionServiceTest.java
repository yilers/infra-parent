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
    void distinguishesDepartmentFromOwnedRecord() {
        var self = service(RowScope.SELF);
        assertEquals(RowScope.SELF, self.getPermission(10L));
        assertFalse(self.hasPermission(10L, 20L));
        assertFalse(self.hasPermission(10L, 20L, null));
        assertTrue(self.hasPermission(10L, 20L, 10L));
        assertFalse(self.hasPermission(10L, 20L, 11L));

        var departments = service(RowScope.departments(List.of(20L)));
        assertTrue(departments.hasPermission(10L, 20L));
        assertTrue(departments.hasPermission(10L, 20L, 11L));
        assertFalse(departments.hasPermission(10L, 30L, 10L));
        assertThrows(CommonException.class, () -> departments.checkPermission(10L, 30L, 10L));
    }

    @Test
    void checksDepartmentRanges() {
        assertDoesNotThrow(() -> service(RowScope.ALL).checkPermission(10L, 20L));
        var rowPermissionService = service(RowScope.departments(List.of(20L, 30L)));
        assertDoesNotThrow(() -> rowPermissionService.checkPermission(10L, 20L));
        assertThrows(CommonException.class, () -> rowPermissionService.checkPermission(10L, 40L));
        assertThrows(CommonException.class, () -> service(RowScope.NONE).checkPermission(10L, 20L));
    }

    @Test
    void selfScopeAllowsOnlyOwnedRecords() {
        var rowPermissionService = service(RowScope.SELF);
        assertDoesNotThrow(() -> rowPermissionService.checkPermission(10L, 20L, 10L));
        assertThrows(CommonException.class, () -> rowPermissionService.checkPermission(10L, 20L, 11L));
        assertThrows(CommonException.class, () -> rowPermissionService.checkPermission(10L, 20L));
    }

    @Test
    void failsClosedWithoutProviderOrCurrentUser() {
        var empty = new StaticListableBeanFactory();
        var rowPermissionService = new RowPermissionService(empty.getBeanProvider(RowPermissionProvider.class));
        assertThrows(CommonException.class, () -> rowPermissionService.checkPermission(10L, 20L));
        assertThrows(CommonException.class, () -> service(RowScope.ALL).checkPermission(null, 20L));
    }

    @Test
    void checksUsingTheMatchedMvcResourceTemplate() {
        var request = new MockHttpServletRequest("POST", "/users/20");
        request.setAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE, "/users/{id}");
        RequestContextHolder.setRequestAttributes(new ServletRequestAttributes(request));
        try {
            var rowPermissionService = service((userId, resource) ->
                    "/users/{id}".equals(resource) ? RowScope.departments(List.of(20L)) : RowScope.NONE);
            assertDoesNotThrow(() -> rowPermissionService.checkPermission(10L, 20L));
            assertEquals(RowScope.NONE, rowPermissionService.getPermission(10L, "/another-resource"));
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
