package io.github.yilers.upm.enums;

import io.github.yilers.core.enums.UserTypeEnum;

/** 平台和租户策略分别判断，只要有一方要求就必须绑定。 */
public enum MfaPolicy {
    OPTIONAL,
    ADMIN_REQUIRED,
    ALL_REQUIRED;

    public boolean requires(String userType) {
        return this == ALL_REQUIRED || this == ADMIN_REQUIRED && UserTypeEnum.ADMIN.getCode().equals(userType);
    }
}
