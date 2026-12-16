package io.github.yilers.upm.service;

import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.entity.UserMfa;

import java.util.List;

/** 用户身份验证器的持久化操作，调用前须建立用户所属租户上下文。 */
public interface UserMfaService {
    UserMfa find(Long userId);

    /** 一次提交绑定及初始密码变更，避免仅其中一项生效。 */
    void bind(UserMfa binding, User passwordChange);

    /** 乐观锁更新最后时间步、恢复码集合。 */
    void update(UserMfa binding);

    /** 按绑定记录和版本物理删除。 */
    void remove(UserMfa binding);

    /** 仅查询需要重新认证的用户 ID。 */
    List<Long> findUnbound(long afterId, String userType, int limit);
}
