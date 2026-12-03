package io.github.yilers.sso.client;

import cn.dev33.satoken.SaManager;
import cn.dev33.satoken.sso.model.SaCheckTicketResult;
import cn.dev33.satoken.sso.processor.SaSsoClientProcessor;
import cn.dev33.satoken.stp.StpUtil;
import cn.dev33.satoken.stp.parameter.SaLoginParameter;
import io.github.yilers.web.exception.CommonException;
import lombok.extern.slf4j.Slf4j;
import tools.jackson.databind.json.JsonMapper;

import java.util.Objects;

/** 以 UPM 的可信身份建立业务系统自己的 Sa-Token 会话。 */
@Slf4j
public class UpmSsoClientService {
    private static final String CONTEXT_KEY_PREFIX = "upm:sso:context:";
    private static final String WEB_DEVICE = "web";
    private static final String CONTEXT_INVALID = "SSO 登录上下文无效，请重新登录";

    private final UpmSsoClientProperties properties;
    private final SaSsoClientProcessor processor;
    private final UpmSsoLoginPolicy loginPolicy;
    // 会话只保存普通 JSON，独立于业务项目和 Sa-Token DAO 的序列化设置。
    private final JsonMapper json = JsonMapper.builder().build();

    public UpmSsoClientService(UpmSsoClientProperties properties, SaSsoClientProcessor processor,
                               UpmSsoLoginPolicy loginPolicy) {
        this.properties = properties;
        this.processor = processor;
        this.loginPolicy = loginPolicy;
    }

    /** 供浏览器构造授权跳转地址。 */
    public PublicConfig publicConfig() {
        return new PublicConfig(properties.getAuthorizeUrl().toString(), properties.getClientId(),
                properties.getCallbackUrl().toString());
    }

    /** 消费一次性 ticket，签发业务 token，并保存当前应用的权限快照。 */
    public LoginResponse login(String ticket) {
        SaCheckTicketResult checked;
        UpmSsoLoginContext context;
        try {
            checked = processor.checkTicket(ticket);
            context = decodeContext(checked);
        } catch (RuntimeException failure) {
            // 上游异常可能包含完整校验 URL 和 ticket，仅记录异常类型。
            log.warn("UPM SSO 换票失败 client={} errorType={}", properties.getClientId(),
                    failure.getClass().getSimpleName());
            throw new CommonException(401, "UPM 单点登录失败，请重新发起登录");
        }
        loginPolicy.check(context);
        String snapshot = json.writeValueAsString(context);
        SaLoginParameter login = new SaLoginParameter()
                .setDeviceType(WEB_DEVICE)
                .setDeviceId(checked.deviceId)
                .setIsShare(false);
        // 本地会话不超过 UPM 此次换票返回的有效期，也保留宿主设定的更短有效期。
        Long upstreamTimeout = checked.remainTokenTimeout;
        if (upstreamTimeout != null && upstreamTimeout > 0) {
            long localTimeout = SaManager.getConfig().getTimeout();
            login.setTimeout(localTimeout > 0 ? Math.min(localTimeout, upstreamTimeout) : upstreamTimeout);
        }
        StpUtil.login(context.user().id(), login);
        try {
            StpUtil.getTokenSession().set(contextKey(), snapshot);
            var token = StpUtil.getTokenInfo();
            return new LoginResponse(token.getTokenName(), token.getTokenValue(),
                    SaManager.getConfig().getTokenPrefix(), token.getTokenTimeout(), context.application().homeUrl());
        } catch (RuntimeException failure) {
            StpUtil.logout();
            throw failure;
        }
    }

    /** 从当前业务 token 读取租户、用户和权限，拒绝其他应用的会话上下文。 */
    public UpmSsoLoginContext current() {
        StpUtil.checkLogin();
        Object snapshot = StpUtil.getTokenSession().get(contextKey());
        if (!(snapshot instanceof String text) || text.isBlank()) {
            throw new CommonException(401, CONTEXT_INVALID);
        }
        UpmSsoLoginContext context;
        try {
            context = json.readValue(text, UpmSsoLoginContext.class);
        } catch (RuntimeException failure) {
            throw new CommonException(401, CONTEXT_INVALID);
        }
        validateContext(context, StpUtil.getLoginId());
        return context;
    }

    /** 通知 UPM 执行单点注销，网络异常时仍清除当前业务 token。 */
    public void logout() {
        UpmSsoLoginContext context = current();
        try {
            processor.ssoClientTemplate.ssoLogout(context.user().id());
        } catch (RuntimeException failure) {
            log.warn("UPM 单点注销通知失败，执行本地注销 client={} errorType={}", properties.getClientId(),
                    failure.getClass().getSimpleName());
            StpUtil.logout();
        }
    }

    /** 使用 Sa-Token 原生处理器校验注销通知签名并清理本地会话。 */
    public Object receiveLogout() {
        try {
            return processor.ssoPushC();
        } catch (RuntimeException failure) {
            log.warn("UPM 注销推送处理失败 client={} errorType={}", properties.getClientId(),
                    failure.getClass().getSimpleName());
            throw new CommonException("UPM 单点注销推送处理失败");
        }
    }

    UpmSsoLoginContext decodeContext(SaCheckTicketResult checked) {
        var source = checked == null || checked.result == null ? null : checked.result.get("upmContext");
        if (source == null || checked.remainTokenTimeout != null
                && (checked.remainTokenTimeout == 0 || checked.remainTokenTimeout < -1)) {
            throw new CommonException(401, CONTEXT_INVALID);
        }
        var context = json.convertValue(source, UpmSsoLoginContext.class);
        validateContext(context, checked.loginId);
        return context;
    }

    private void validateContext(UpmSsoLoginContext context, Object loginId) {
        if (context == null || context.user() == null || context.user().id() == null
                || context.application() == null || context.application().tenantId() == null
                || !properties.getClientId().equals(context.application().clientId())
                || !Objects.equals(context.user().id().toString(), Objects.toString(loginId, null))) {
            throw new CommonException(401, CONTEXT_INVALID);
        }
    }

    private String contextKey() {
        return CONTEXT_KEY_PREFIX + properties.getClientId();
    }

    public record PublicConfig(String authorizeUrl, String client, String callbackUrl) {}

    public record LoginResponse(String tokenName, String tokenValue, String tokenPrefix, long tokenTimeout,
                                String homeUrl) {
        @Override
        public String toString() {
            return "LoginResponse[tokenName=" + tokenName + ", tokenTimeout=" + tokenTimeout + "]";
        }
    }
}
