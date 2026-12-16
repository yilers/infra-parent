package io.github.yilers.upm.mapper;

import io.github.yilers.upm.entity.UserMfa;
import io.github.yilers.web.mybatis.CustomMapper;
import org.apache.ibatis.annotations.Param;

import java.util.List;

/** 用户验证器持久化，所有操作均在可信租户上下文中执行。 */
public interface UserMfaMapper extends CustomMapper<UserMfa> {

    /** 分页查询需要立即重新登录的账号，不加载密码、密钥等字段。 */
    List<Long> findUnbound(@Param("afterId") long afterId, @Param("userType") String userType,
                            @Param("limit") int limit);
}
