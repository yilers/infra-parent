package io.github.yilers.upm.handler;

import io.github.yilers.web.permission.row.RowPermissionService;
import io.github.yilers.upm.entity.Dept;
import io.github.yilers.upm.request.SortMoveRequest;
import io.github.yilers.upm.service.DeptService;
import io.github.yilers.upm.service.DeptLeaderService;
import io.github.yilers.upm.service.UserService;
import io.github.yilers.web.exception.CommonException;
import org.junit.jupiter.api.Test;
import cn.dev33.satoken.stp.StpUtil;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.AfterEach;
import org.mockito.MockedStatic;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class DeptOptimisticLockTest {
    private MockedStatic<StpUtil> login;

    @BeforeEach
    void login() {
        login = org.mockito.Mockito.mockStatic(StpUtil.class);
    }

    @AfterEach
    void closeLogin() {
        login.close();
    }
    private final DeptService service = mock(DeptService.class);
    private final DeptHandler handler = new DeptHandler(service, mock(DeptLeaderService.class),
            mock(UserService.class), mock(CommonHandler.class), mock(RowPermissionService.class));

    @Test
    void sortingUsesLoadedVersionsAndReportsConflict() {
        Dept first = dept(10L, 1, 3);
        Dept second = dept(20L, 2, 7);
        when(service.findByIdList(List.of(10L, 20L))).thenReturn(List.of(first, second));
        when(service.updateById(first)).thenReturn(true);
        when(service.updateById(second)).thenReturn(false);
        SortMoveRequest request = new SortMoveRequest();
        request.setFId(10L);
        request.setSId(20L);

        assertThrows(CommonException.class, () -> handler.sortOrder(request));
        verify(service).updateById(first);
        verify(service).updateById(second);
        verify(service, never()).cleanCache(10L);
        verify(service, never()).cleanCache(20L);
    }

    @Test
    void successfulSortingClearsBothDepartmentCaches() {
        Dept first = dept(10L, 1, 3);
        Dept second = dept(20L, 2, 7);
        when(service.findByIdList(List.of(10L, 20L))).thenReturn(List.of(first, second));
        when(service.updateById(first)).thenReturn(true);
        when(service.updateById(second)).thenReturn(true);
        SortMoveRequest request = new SortMoveRequest();
        request.setFId(10L);
        request.setSId(20L);

        handler.sortOrder(request);

        verify(service).cleanCache(10L);
        verify(service).cleanCache(20L);
    }

    private Dept dept(Long id, Integer sortNumber, Integer version) {
        Dept dept = new Dept();
        dept.setId(id);
        dept.setParentId(0L);
        dept.setSortNumber(sortNumber);
        dept.setVersion(version);
        dept.setOperable(1);
        return dept;
    }
}
