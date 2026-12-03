package io.github.yilers.sso.client;

/** 业务可提供一个 Bean，在建立本地会话前校验该用户是否允许进入业务系统。 */
@FunctionalInterface
public interface UpmSsoLoginPolicy {
    /** 拒绝时抛出业务异常。本地登录 ID 沿用 UPM 用户 ID，以便单点注销匹配。 */
    void check(UpmSsoLoginContext context);
}
