package io.github.yilers.upm.i18n;

import io.github.yilers.web.i18n.MessageCode;
import lombok.Getter;
import lombok.RequiredArgsConstructor;

/** UPM 模块的用户提示。 */
@Getter
@RequiredArgsConstructor
public enum UpmMessage implements MessageCode {

    SYNC_CONFIG("upm.sync.config", "请检查组织同步开关、企业标识和平台应用配置"),
    SYNC_REMOTE("upm.sync.remote", "通讯录读取失败，请检查平台应用权限和可见范围"),
    SYNC_STALE("upm.sync.stale", "同步预览已过期或配置已变化，请重新预览"),
    SYNC_BUSY("upm.sync.busy", "已有同步任务执行中，请稍后再试"),
    SYNC_OPTIONS("upm.sync.options", "请检查部门范围、普通角色和账号规则"),
    // 登录认证
    LOGIN_INVALID_CREDENTIALS("upm.login.invalid-credentials", "账号或密码错误"),
    LOGIN_TENANT_DISABLED("upm.login.tenant-disabled", "租户已禁用"),
    LOGIN_ACCOUNT_DISABLED("upm.login.account-disabled", "账号暂不可用"),
    LOGIN_ACCOUNT_LOCKED("upm.login.account-locked", "登录失败次数过多，请{0}分钟后再试"),

    MFA_EXPIRED("upm.mfa.expired", "验证已失效，请重新开始"),
    MFA_INVALID("upm.mfa.invalid", "验证码无效或已使用，请重试"),
    MFA_LOCKED("upm.mfa.locked", "验证失败次数过多，请稍后重试"),
    MFA_KEY("upm.mfa.key", "双因素认证密钥未配置或无效，请联系管理员"),
    MFA_REQUIRED("upm.mfa.required", "当前策略要求绑定身份验证器，不能解除绑定"),
    MFA_FORBIDDEN("upm.mfa.forbidden", "无法重置该用户的双因素认证"),
    MFA_PASSWORD("upm.mfa.password", "请设置不同于初始密码的新密码"),
    MFA_CHANGED("upm.mfa.changed", "认证状态已更改，请刷新后重试"),
    // 用户管理
    USER_NOT_FOUND("upm.user.not-found", "用户不存在"),
    USER_ACCOUNT_EXISTS("upm.user.account-exists", "账号已存在"),
    USER_NOT_OPERABLE("upm.user.not-operable", "数据不可操作"),
    USER_CANNOT_OPERATE_SELF("upm.user.cannot-operate-self", "不能操作自己"),
    USER_CANNOT_DELETE_SELF("upm.user.cannot-delete-self", "不能删除自己"),
    USER_DISABLE_TYPE_REQUIRED("upm.user.disable-type-required", "请选择停用类型"),
    USER_BAN_REASON_REQUIRED("upm.user.ban-reason-required", "请填写封禁原因"),
    USER_DEPT_LEADER("upm.user.dept-leader", "该用户仍担任部门主管，请先调整部门主管"),
    USER_PASSWORD_DIGEST_INVALID("upm.user.password-digest-invalid", "密码必须提交小写十六进制 SM3 摘要"),
    USER_OLD_PASSWORD_INCORRECT("upm.user.old-password-incorrect", "旧密码错误"),
    USER_PASSWORD_UPDATE_FAILED("upm.user.password-update-failed", "修改密码失败 刷新重试"),
    USER_UPDATE_CONFLICT_REFRESH("upm.user.update-conflict-refresh", "更新失败 数据已经变更，请刷新后重试"),
    USER_TENANT_MISMATCH("upm.user.tenant-mismatch", "用户不存在或不属于当前租户"),
    USER_SCOPE_INVALID_PATH("upm.user.scope-invalid-path", "接口路径格式错误或重复"),
    USER_SCOPE_DEPT_REQUIRED("upm.user.scope-dept-required", "自定义数据权限必须选择部门"),
    USER_SCOPE_DEPT_NOT_FOUND("upm.user.scope-dept-not-found", "部门不存在或不属于当前租户"),
    USER_SCOPE_DEPT_LIMIT("upm.user.scope-dept-limit", "自定义部门数量超出存储范围"),
    USER_BATCH_SAVE_FAILED("upm.user.batch-save-failed", "批量新增用户失败"),
    USER_BATCH_ROLE_SAVE_FAILED("upm.user.batch-role-save-failed", "批量保存用户角色失败");

    private final String key;
    private final String defaultMessage;

    @Override
    public String getBasename() {
        return "i18n/upm-messages";
    }
}
