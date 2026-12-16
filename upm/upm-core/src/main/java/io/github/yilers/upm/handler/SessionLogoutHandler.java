package io.github.yilers.upm.handler;

import cn.dev33.satoken.sso.template.SaSsoServerTemplate;
import cn.dev33.satoken.stp.StpUtil;
import com.alicp.jetcache.Cache;
import com.alicp.jetcache.CacheManager;
import io.github.yilers.core.constant.CommonConst;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

/** 统一处理主动退出、身份验证器变更和租户策略收紧时的缓存清理与单点注销。 */
@Slf4j
@Component
@RequiredArgsConstructor
public class SessionLogoutHandler {
    private final CacheManager cacheManager;
    private final SaSsoServerTemplate ssoServerTemplate;

    public void logout(Long userId) {
        // 清除缓存
        try {
            log.info("用户退出登录: {}", userId);
            Cache<Object, Object> userRole = cacheManager.getCache(CommonConst.USER_ROLE_CACHE_NAME);
            if (userRole != null) {
                boolean remove = userRole.remove(userId);
                log.info("清除用户角色缓存: {}", remove);
            }
            Cache<Object, Object> userDataScope = cacheManager.getCache(CommonConst.USER_DATA_SCOPE_CACHE_NAME);
            if (userDataScope != null) {
                boolean remove = userDataScope.remove(userId);
                log.info("清除用户数据权限缓存: {}", remove);
            }
            Cache<Object, Object> user = cacheManager.getCache(CommonConst.USER_CACHE_NAME);
            if (user != null) {
                boolean remove = user.remove(userId);
                log.info("清除单用户缓存: {}", remove);
            }
            Cache<Object, Object> userCurrentInfo = cacheManager.getCache(CommonConst.USER_CURRENT_INFO_CACHE_NAME);
            if (userCurrentInfo != null) {
                boolean remove = userCurrentInfo.remove(userId);
                log.info("清除用户当前详细信息缓存: {}", remove);
            }
        } finally {
            try {
                // 同时注销认证中心会话，并由 Sa-Token 向已登记的业务应用推送单点注销。
                ssoServerTemplate.ssoLogout(userId);
            } catch (Exception e) {
                // 业务应用通知失败不能阻断 UPM 自身退出，保留原有本地注销作为兜底。
                log.warn("SSO客户端注销通知失败，继续注销UPM本地会话，用户: {}", userId, e);
                StpUtil.logout(userId);
            }
        }
    }
}
