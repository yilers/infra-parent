package io.github.yilers.upm.thirdauth;

import cn.hutool.v7.core.text.StrUtil;
import io.github.yilers.upm.entity.UserThird;
import io.github.yilers.upm.i18n.UpmAccessMessage;
import io.github.yilers.upm.service.UserThirdService;
import io.github.yilers.web.exception.CommonException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.Objects;

/** 登录、个人绑定、通讯录同步共享同一套身份判定，在当前租户和平台内匹配。 */
@Component
@RequiredArgsConstructor
public class ThirdAuthIdentityResolver {

    private final UserThirdService userThirdService;

    /** 两种标识可能只返回一种。都存在时必须相容，禁止用其中一项掩盖冲突。 */
    public UserThird resolve(String platform, String openId, String unionId) {
        if (StrUtil.isBlank(openId) && StrUtil.isBlank(unionId)) {
            throw new CommonException(UpmAccessMessage.THIRD_BOUND_USER_INVALID);
        }
        UserThird byOpen = StrUtil.isBlank(openId) ? null
                : userThirdService.findByOpenIdAndPlatform(openId, platform);
        UserThird byUnion = StrUtil.isBlank(unionId) ? null
                : userThirdService.findByUnionIdAndPlatform(unionId, platform);
        UserThird owner = byOpen == null ? byUnion : byOpen;
        if (owner != null && (byUnion != null && !Objects.equals(owner.getUserId(), byUnion.getUserId())
                || conflicts(owner.getOpenId(), openId) || conflicts(owner.getUnionId(), unionId))) {
            throw new CommonException(UpmAccessMessage.THIRD_ALREADY_BOUND);
        }
        return owner;
    }

    private boolean conflicts(String saved, String supplied) {
        return StrUtil.isNotBlank(saved) && StrUtil.isNotBlank(supplied) && !saved.equals(supplied);
    }
}
