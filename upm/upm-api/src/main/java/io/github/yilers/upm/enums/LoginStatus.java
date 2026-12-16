package io.github.yilers.upm.enums;

/** 仅 SUCCESS 表示已完成所有登录步骤，可使用正式令牌。 */
public enum LoginStatus {
    SUCCESS, MFA_REQUIRED, MFA_BIND_REQUIRED
}
