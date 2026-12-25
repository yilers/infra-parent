package io.github.yilers.core.constant;

/**
 * 公共常量
 *
 * @author zhanghui
 * @since 2023/9/11 10:14
 */

public class CommonConst {

    /**
     * 平台模板租户ID
     */
    public static final Long PLATFORM_TENANT_ID = 1L;

    /**
     * 1-是 0-否
     */
    public static final Integer YES = 1;
    /**
     * 否
     */
    public static final Integer NO = 0;

    /**
     * 权限类型 1-菜单 2-按钮
     */
    public static final Integer MENU = 1;
    /**
     * 按钮
     */
    public static final Integer BUTTON = 2;

    /**
     * 内部调用
     */
    public static final String INNER = "inner";

    /**
     * User-Id
     */
    public static final String HEADER_USER_ID = "User-Id";

    /**
     * 平台管理员
     */
    public static final String PLATFORM_ADMIN_ROLE_NAME = "平台管理员";

    /**
     * 平台管理员角色编码
     */
    public static final String PLATFORM_ADMIN_ROLE_CODE = "platformAdmin";

    /**
     * 租户管理员角色编码
     */
    public static final String TENANT_ADMIN_ROLE_CODE = "tenantAdmin";

    /**
     * 部门管理员角色编码
     */
    public static final String DEPT_ADMIN_ROLE_CODE = "deptAdmin";

    /**
     * 用户基本信息缓存名称
     */
    public static final String USER_CACHE_NAME = "user:";

    /**
     * 应用缓存名称
     */
    public static final String APP_CACHE_NAME = "app:";

    /**
     * 租户缓存名称
     */
    public static final String TENANT_CACHE_NAME = "tenant:";

    /**
     * 当前用户详细信息缓存名称
     */
    public static final String USER_CURRENT_INFO_CACHE_NAME = "user:currentInfo:";

    /**
     * 用户角色缓存名称
     */
    public static final String USER_ROLE_CACHE_NAME = "userRole:";

    /**
     * 用户数据权限覆盖配置缓存名称
     */
    public static final String USER_DATA_SCOPE_CACHE_NAME = "userDataScope:";

    /**
     * 第三方账号绑定OAuth2 state缓存名称
     */
    public static final String THIRD_AUTH_BIND_STATE_CACHE_NAME = "thirdAuth:bindState:";

    /**
     * 第三方账号登录OAuth2 state缓存名称
     */
    public static final String THIRD_AUTH_LOGIN_STATE_CACHE_NAME = "thirdAuth:loginState:";

    /** 组织同步预览按租户和操作人隔离，执行锁按租户隔离。 */
    public static final String ORG_SYNC_PREVIEW = "upm:org:preview:";
    public static final String ORG_SYNC_LOCK = "upm:org:sync:";

    /**
     * 账号密码登录失败次数缓存名称
     */
    public static final String LOGIN_FAILURE_CACHE_NAME = "loginRisk:failure:";

    /**
     * 账号密码登录锁定缓存名称
     */
    public static final String LOGIN_LOCK_CACHE_NAME = "loginRisk:lock:";

    /** 双因素认证的临时凭证、用户锁与失败计数。 */
    public static final String MFA_CACHE_PREFIX = "upm:mfa:";

    /**
     * 部门缓存名称
     */
    public static final String DEPT_CACHE_NAME = "dept:";

    /**
     * 初始化密码
     */
    public static final String INIT_PWD = "yilers@123";

}
