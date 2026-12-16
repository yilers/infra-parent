package io.github.yilers.upm.service;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.entity.UserMfa;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.upm.mapper.UserMfaMapper;
import io.github.yilers.web.exception.CommonException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;

/** 只保存已验证的绑定。用户级锁之外再用唯一索引和版本号保护并发写入。 */
@Service
@RequiredArgsConstructor
public class UserMfaServiceImpl implements UserMfaService {
    private final UserMfaMapper userMfaMapper;
    private final UserService userService;

    @Override
    public UserMfa find(Long userId) {
        return userMfaMapper.selectOne(Wrappers.<UserMfa>lambdaQuery().eq(UserMfa::getUserId, userId));
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void bind(UserMfa binding, User passwordChange) {
        if (passwordChange != null && !userService.updateById(passwordChange)) {
            throw new CommonException(UpmMessage.USER_PASSWORD_UPDATE_FAILED);
        }
        if (binding.getId() == null) {
            binding.setVersion(1);
            binding.setCreateTime(binding.getBindTime());
            binding.setUpdateTime(binding.getBindTime());
            check(userMfaMapper.insert(binding));
        } else {
            update(binding);
        }
    }

    @Override
    public void update(UserMfa binding) {
        binding.setUpdateTime(LocalDateTime.now());
        check(userMfaMapper.updateById(binding));
    }

    @Override
    public void remove(UserMfa binding) {
        check(userMfaMapper.delete(Wrappers.<UserMfa>lambdaQuery()
                .eq(UserMfa::getId, binding.getId()).eq(UserMfa::getVersion, binding.getVersion())));
    }

    @Override
    public List<Long> findUnbound(long afterId, String userType, int limit) {
        return userMfaMapper.findUnbound(afterId, userType, limit);
    }

    private void check(int rows) {
        if (rows != 1) {
            throw new CommonException(UpmMessage.MFA_CHANGED);
        }
    }
}
