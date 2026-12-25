package io.github.yilers.upm.handler;

import com.baomidou.mybatisplus.core.MybatisConfiguration;
import com.baomidou.mybatisplus.core.metadata.TableInfoHelper;
import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.upm.entity.OrgSyncMapping;
import io.github.yilers.upm.entity.ThirdAuthConfig;
import io.github.yilers.upm.thirdauth.ThirdAuthIdentityResolver;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.entity.UserThird;
import io.github.yilers.upm.mapper.OrgSyncMappingMapper;
import io.github.yilers.upm.orgsync.OrgSyncProvider.Member;
import io.github.yilers.upm.request.OrgSyncRequest;
import io.github.yilers.upm.service.DeptService;
import io.github.yilers.upm.service.UserRoleService;
import io.github.yilers.upm.service.UserService;
import io.github.yilers.upm.service.UserThirdService;
import io.github.yilers.web.context.RequestContextHolder;
import org.apache.ibatis.builder.MapperBuilderAssistant;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class OrgSyncWriterTest {
    private final OrgSyncMappingMapper mappings = mock(OrgSyncMappingMapper.class);
    private final UserService users = mock(UserService.class);
    private final UserRoleService roles = mock(UserRoleService.class);
    private final UserThirdService bindings = mock(UserThirdService.class);
    private final OrgSyncWriter writer = new OrgSyncWriter(mappings, mock(DeptService.class), users, roles, bindings, new ThirdAuthIdentityResolver(bindings));
    private final ThirdAuthConfig config = new ThirdAuthConfig();
    private final Member person = new Member("external", null, "union", "张三", "", "", "2", List.of("2"));
    private final OrgSyncRequest.Options options = new OrgSyncRequest.Options(
            OrgSyncRequest.Mode.INSERT_UPDATE, OrgSyncRequest.Rule.PINYIN, 10L, List.of(30L), List.of());

    @BeforeEach
    void prepare() {
        TableInfoHelper.initTableInfo(new MapperBuilderAssistant(new MybatisConfiguration(), "org-sync"), OrgSyncMapping.class);
        RequestContextHolder.setTenantId(9L);
        RequestContextHolder.setUserId(11L);
        config.setTenantId(9L);
        config.setPlatform("dingTalk");
        config.setExternalOrgId("org");
    }

    @AfterEach
    void clear() {
        RequestContextHolder.clear();
    }

    @Test
    void createsAccountRoleBindingAndMappingForTheSameTenant() {
        when(users.save(any(User.class))).thenAnswer(call -> {
            User user = call.getArgument(0);
            user.setId(123L);
            assertEquals("张三", user.getNickname());
            assertEquals(CommonConst.YES, user.getUsable());
            assertTrue(user.getExpand().contains("\"initPwd\":true"));
            assertNotEquals("test-password", user.getPassword());
            return true;
        });
        when(bindings.save(any(UserThird.class))).thenReturn(true);
        when(mappings.insert(any(OrgSyncMapping.class))).thenReturn(1);
        assertEquals(OrgSyncWriter.Change.ADD, writer.employee(config, person, 20L, options, null,
                "zhangsan@demo.cn", "test-password"));
        verify(roles).saveUserRoleRelation(123L, List.of(30L));
        var binding = ArgumentCaptor.forClass(UserThird.class);
        verify(bindings).save(binding.capture());
        assertEquals(9L, binding.getValue().getTenantId());
        assertEquals(123L, binding.getValue().getUserId());
        assertEquals("union", binding.getValue().getUnionId());
        var record = ArgumentCaptor.forClass(OrgSyncMapping.class);
        verify(mappings).insert(record.capture());
        assertEquals(9L, record.getValue().getTenantId());
        assertEquals(123L, record.getValue().getLocalId());
    }

    @Test
    void refusesToRebindAfterUserRemovedTheLoginBinding() {
        OrgSyncMapping mapping = new OrgSyncMapping();
        mapping.setLocalId(123L);
        when(mappings.selectOne(any())).thenReturn(mapping);
        assertThrows(IllegalStateException.class, () -> writer.identity(config, person));
        verify(bindings, never()).save(any(UserThird.class));
        verifyNoInteractions(users, roles);
    }
}
