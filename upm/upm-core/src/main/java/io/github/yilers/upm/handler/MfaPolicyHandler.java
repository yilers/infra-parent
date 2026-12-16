package io.github.yilers.upm.handler;

import cn.dev33.satoken.stp.StpUtil;
import io.github.yilers.core.enums.UserTypeEnum;
import io.github.yilers.upm.enums.MfaPolicy;
import io.github.yilers.upm.mfa.MfaCipher;
import io.github.yilers.upm.service.UserMfaService;
import io.github.yilers.web.context.RequestContextHolder;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.util.List;

/** 平台设置是最低要求，租户只能加强。立即生效只注销受影响且尚未绑定的用户。 */
@Component
@RequiredArgsConstructor
public class MfaPolicyHandler {
    private static final int PAGE_SIZE = 200;
    private final MfaCipher cipher;
    private final UserMfaService bindings;
    private final SessionLogoutHandler sessions;

    @Value("${upm.mfa.policy:OPTIONAL}")
    private MfaPolicy platformPolicy;

    public MfaPolicy effective(MfaPolicy tenantPolicy) {
        if (platformPolicy == MfaPolicy.ALL_REQUIRED || tenantPolicy == MfaPolicy.ALL_REQUIRED) {
            return MfaPolicy.ALL_REQUIRED;
        }
        return platformPolicy == MfaPolicy.ADMIN_REQUIRED ? platformPolicy : tenantPolicy;
    }

    /** 策略事务回滚时不能让在线用户下线。 */
    public void onSave(Long tenantId, MfaPolicy policy, boolean immediate) {
        MfaPolicy effective = effective(policy);
        if (effective == MfaPolicy.OPTIONAL) {
            return;
        }
        cipher.checkKey();
        if (immediate) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    logoutUnbound(tenantId, effective);
                }
            });
        }
    }

    private void logoutUnbound(Long tenantId, MfaPolicy policy) {
        Long previous = RequestContextHolder.getTenantId();
        try {
            RequestContextHolder.setTenantId(tenantId);
            String type = policy == MfaPolicy.ADMIN_REQUIRED ? UserTypeEnum.ADMIN.getCode() : null;
            long afterId = 0;
            List<Long> page;
            do {
                page = bindings.findUnbound(afterId, type, PAGE_SIZE);
                for (Long userId : page) {
                    // 不为离线账号清空缓存或广播 SSO 注销消息。
                    if (StpUtil.isLogin(userId)) {
                        sessions.logout(userId);
                    }
                    afterId = userId;
                }
            } while (page.size() == PAGE_SIZE);
        } finally {
            RequestContextHolder.setTenantId(previous);
        }
    }
}
