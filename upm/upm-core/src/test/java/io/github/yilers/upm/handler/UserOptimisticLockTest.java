package io.github.yilers.upm.handler;

import io.github.yilers.web.permission.row.RowPermissionService;
import cn.dev33.satoken.stp.StpUtil;
import cn.hutool.v7.crypto.digest.BCrypt;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.mapper.UserMapper;
import com.baomidou.mybatisplus.core.MybatisConfiguration;
import com.baomidou.mybatisplus.core.metadata.TableInfoHelper;
import org.apache.ibatis.builder.MapperBuilderAssistant;
import com.baomidou.mybatisplus.core.MybatisSqlSessionFactoryBuilder;
import com.baomidou.mybatisplus.extension.plugins.MybatisPlusInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.OptimisticLockerInnerInterceptor;
import org.apache.ibatis.datasource.unpooled.UnpooledDataSource;
import org.apache.ibatis.mapping.Environment;
import org.apache.ibatis.transaction.jdbc.JdbcTransactionFactory;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import tools.jackson.databind.json.JsonMapper;
import io.github.yilers.upm.enums.UserDisableTypeEnum;
import io.github.yilers.upm.request.UserStatusRequest;
import io.github.yilers.upm.request.UserRequest;
import io.github.yilers.upm.request.UserProfileUpdateRequest;
import io.github.yilers.upm.request.UserUpdatePwdRequest;
import io.github.yilers.upm.service.RolePermissionService;
import io.github.yilers.upm.service.DeptLeaderService;
import io.github.yilers.upm.service.UserRoleService;
import io.github.yilers.upm.service.UserService;
import io.github.yilers.web.exception.CommonException;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.MockedStatic;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.mockStatic;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class UserOptimisticLockTest {
    private final UserService userService = mock(UserService.class);
    private final UserRoleService userRoleService = mock(UserRoleService.class);
    private final CommonHandler commonHandler = mock(CommonHandler.class);
    private final RowPermissionService rowPermissionService = mock(RowPermissionService.class);
    private final AuthHandler authHandler = mock(AuthHandler.class);
    private final UserHandler handler = new UserHandler(userService, userRoleService,
            mock(RolePermissionService.class), commonHandler, rowPermissionService, authHandler,
            mock(ApplicationAccessHandler.class), mock(LoginRiskHandler.class),
            mock(DeptLeaderHandler.class), mock(DeptLeaderService.class), mock(RoleAssignmentHandler.class));

    @Test
    void profileUpdateOnlyWritesCurrentUsersPersonalFields() {
        UserProfileUpdateRequest request = new UserProfileUpdateRequest();
        request.setVersion(3);
        request.setName("张三");
        request.setNickname("小张");
        request.setPhoto("avatar.png");
        when(userService.updateById(any())).thenReturn(true);

        try (MockedStatic<StpUtil> stp = mockStatic(StpUtil.class)) {
            stp.when(StpUtil::getLoginIdAsLong).thenReturn(10L);
            handler.updateProfile(request);
        }

        ArgumentCaptor<User> captor = ArgumentCaptor.forClass(User.class);
        verify(userService).updateById(captor.capture());
        User update = captor.getValue();
        assertEquals(10L, update.getId());
        assertEquals(3, update.getVersion());
        assertEquals("小张", update.getNickname());
        assertNull(update.getAccount());
        assertNull(update.getDeptId());
        assertNull(update.getPositionId());
        assertNull(update.getPassword());
        verify(userRoleService, never()).deleteByUserId(any());
        verify(userService).cleanCache(10L);
    }

    @Test
    void updateUsesClientVersionAndReportsConflict() {
        User user = user(10L, 2);
        when(userService.getById(10L)).thenReturn(user);
        when(userService.findByAccount("user@yilers.com")).thenReturn(user);
        when(userService.updateById(any())).thenReturn(false);
        UserRequest request = request();

        try (MockedStatic<StpUtil> stp = mockStatic(StpUtil.class)) {
            stp.when(StpUtil::getLoginIdAsLong).thenReturn(99L);
            assertThrows(CommonException.class, () -> handler.updateUser(request));
        }

        verify(rowPermissionService).checkPermission(99L, 30L);
        verify(userRoleService, never()).deleteByUserId(any());
    }

    @ParameterizedTest
    @ValueSource(strings = {"MySQL", "PostgreSQL"})
    void statusRoundTripPreservesNotes(String mode) throws Exception {
        var configuration = new MybatisConfiguration();
        var source = new UnpooledDataSource("org.h2.Driver", "jdbc:h2:mem:status;MODE=" + mode, "sa", "");
        configuration.setEnvironment(new Environment("test", new JdbcTransactionFactory(), source));
        var interceptor = new MybatisPlusInterceptor();
        interceptor.addInnerInterceptor(new OptimisticLockerInnerInterceptor());
        configuration.addInterceptor(interceptor);
        configuration.addMapper(UserMapper.class);
        try (var session = new MybatisSqlSessionFactoryBuilder().build(configuration).openSession(true);
             var sql = session.getConnection().createStatement();
             MockedStatic<StpUtil> stp = mockStatic(StpUtil.class)) {
            sql.execute("""
                    CREATE TABLE upm_user (id BIGINT, version INT, usable INT, deleted INT, disable_type INT,
                        disable_reason VARCHAR(500), remark VARCHAR(500), update_time TIMESTAMP)
                    """);
            sql.execute("INSERT INTO upm_user VALUES (10,2,1,0,NULL,NULL,'保留',NULL)");
            UserMapper mapper = session.getMapper(UserMapper.class);
            stp.when(StpUtil::getLoginIdAsLong).thenReturn(99L);
            User user = user(10L, 2);
            when(userService.getById(10L)).thenReturn(user);
            when(userService.update(any(User.class), any())).thenAnswer(call ->
                    mapper.update(call.getArgument(0), call.getArgument(1)) == 1);
            UserStatusRequest request = JsonMapper.builder().build().readValue("""
                    {"id":10,"version":2,"usable":0,"disableType":3,"disableReason":" 违规 "}
                    """, UserStatusRequest.class);
            handler.usable(request);
            verify(authHandler).logout(10L);
            try (var result = sql.executeQuery("SELECT * FROM upm_user")) {
                assertTrue(result.next());
                assertEquals(3, result.getInt("disable_type"));
                assertEquals("违规", result.getString("disable_reason"));
                assertEquals(0, result.getInt("usable"));
            }
            user.setVersion(3);
            user.setUsable(0);
            request.setVersion(3);
            request.setUsable(1);
            handler.usable(request);
            try (var result = sql.executeQuery("SELECT * FROM upm_user")) {
                assertTrue(result.next());
                assertEquals(1, result.getInt("usable"));
                assertEquals(4, result.getInt("version"));
                assertNull(result.getObject("disable_type"));
                assertNull(result.getObject("disable_reason"));
                assertEquals("保留", result.getString("remark"));
            }
        }
    }

    @Test
    void banRequiresReasonAndCurrentVersion() {
        when(userService.getById(10L)).thenReturn(user(10L, 2));
        UserStatusRequest request = operate(10L);
        request.setDisableType(UserDisableTypeEnum.BANNED);
        request.setDisableReason("  ");
        try (MockedStatic<StpUtil> stp = mockStatic(StpUtil.class)) {
            stp.when(StpUtil::getLoginIdAsLong).thenReturn(99L);
            assertThrows(CommonException.class, () -> handler.usable(request));
            request.setDisableReason("违规");
            request.setVersion(1);
            assertThrows(CommonException.class, () -> handler.usable(request));
        }
        verify(userService, never()).update(any(User.class), any());
    }

    @Test
    void failedDisableDoesNotLogoutUser() {
        TableInfoHelper.initTableInfo(new MapperBuilderAssistant(new MybatisConfiguration(), "user-status"), User.class);
        User user = user(10L, 2);
        when(userService.getById(10L)).thenReturn(user);

        try (MockedStatic<StpUtil> stp = mockStatic(StpUtil.class)) {
            stp.when(StpUtil::getLoginIdAsLong).thenReturn(99L);
            assertThrows(CommonException.class, () -> handler.usable(operate(10L)));
        }

        verify(authHandler, never()).logout(10L);
    }

    @Test
    void passwordChangeClearsInitialFlagAndUserCache() {
        User user = user(10L, 2);
        user.setPassword(BCrypt.hashpw("old-password"));
        user.setExpand("{\"initPwd\":true,\"theme\":\"dark\"}");
        when(userService.getById(10L)).thenReturn(user);
        when(userService.updateById(any())).thenReturn(true);
        UserUpdatePwdRequest request = new UserUpdatePwdRequest();
        request.setUserId(10L);
        request.setOldPwd("old-password");
        request.setNewPwd("new-password");

        handler.updatePwd(request);

        ArgumentCaptor<User> captor = ArgumentCaptor.forClass(User.class);
        verify(userService).updateById(captor.capture());
        assertFalse(UserExpandHelper.isInitPwd(captor.getValue().getExpand()));
        assertTrue(captor.getValue().getExpand().contains("\"theme\":\"dark\""));
        verify(userService).cleanCache(10L);
    }

    private UserRequest request() {
        UserRequest request = new UserRequest();
        request.setId(10L);
        request.setAccount("user@yilers.com");
        request.setDeptId(30L);
        request.setRoleIdList(List.of(1L));
        request.setVersion(1);
        return request;
    }

    private User user(Long id, Integer version) {
        User user = new User();
        user.setId(id);
        user.setAccount("user@yilers.com");
        user.setDeptId(20L);
        user.setOperable(1);
        user.setUsable(1);
        user.setVersion(version);
        return user;
    }

    private UserStatusRequest operate(Long id) {
        UserStatusRequest request = new UserStatusRequest();
        request.setVersion(2);
        request.setUsable(0);
        request.setDisableType(UserDisableTypeEnum.MANUAL);
        request.setId(id);
        return request;
    }
}
