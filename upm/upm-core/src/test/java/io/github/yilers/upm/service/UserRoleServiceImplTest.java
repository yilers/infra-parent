package io.github.yilers.upm.service;

import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.upm.mapper.UserRoleMapper;
import io.github.yilers.web.exception.CommonException;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class UserRoleServiceImplTest {
    @Test
    void comparesInsertedCountWithUniqueRoleCount() {
        var mapper = mock(UserRoleMapper.class);
        when(mapper.insertBatchSomeColumn(anyCollection())).thenReturn(2);

        new UserRoleServiceImpl(mapper).saveUserRoleRelation(1L, List.of(10L, 10L, 20L));

        verify(mapper).insertBatchSomeColumn(argThat(rows -> rows.size() == 2));
    }

    @Test
    void rejectsIncompleteRoleInsert() {
        var mapper = mock(UserRoleMapper.class);
        when(mapper.insertBatchSomeColumn(anyCollection())).thenReturn(1);
        var service = new UserRoleServiceImpl(mapper);

        var exception = assertThrows(CommonException.class,
                () -> service.saveUserRoleRelation(1L, List.of(10L, 20L)));
        assertEquals(UpmMessage.USER_BATCH_ROLE_SAVE_FAILED, exception.getMessageCode());
    }
}
