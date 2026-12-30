package io.github.yilers.upm.handler;

import cn.dev33.satoken.stp.SaTokenInfo;
import cn.dev33.satoken.stp.StpUtil;
import cn.hutool.v7.core.bean.BeanUtil;
import cn.hutool.v7.core.text.StrUtil;
import cn.hutool.v7.core.util.ObjUtil;
import cn.hutool.v7.crypto.digest.BCrypt;
import io.github.yilers.auth.AuthService;
import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.upm.entity.Permission;
import io.github.yilers.upm.entity.Role;
import io.github.yilers.upm.entity.Tenant;
import io.github.yilers.upm.entity.TenantLoginPolicy;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.enums.LoginStatus;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.upm.request.LoginRequest;
import io.github.yilers.upm.request.MfaVerifyRequest;
import io.github.yilers.upm.response.LoginResponse;
import io.github.yilers.upm.service.RolePermissionService;
import io.github.yilers.upm.service.TenantLoginPolicyService;
import io.github.yilers.upm.service.TenantService;
import io.github.yilers.upm.service.UserRoleService;
import io.github.yilers.upm.service.UserService;
import io.github.yilers.upm.support.PasswordDigest;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.exception.CommonException;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Primary;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.stream.Collectors;

@Component
@Primary
@RequiredArgsConstructor
@SuppressWarnings("all")
public class AuthHandler implements AuthService {
    private final UserService userService;
    private final TenantService tenantService;
    private final UserRoleService userRoleService;
    private final RolePermissionService rolePermissionService;
    private final SessionLogoutHandler sessions;
    private final ApplicationAccessHandler applicationAccessHandler;
    private final MfaHandler mfaHandler;
    private final TenantLoginPolicyService policies;
    private final LoginRiskHandler loginRiskHandler;

    public LoginResponse login(LoginRequest loginRequest) {
        String account = loginRequest.getAccount();
        String password = loginRequest.getPassword();
        String device = loginRequest.getDevice();
        User user = userService.findByAccount(account);
        if (ObjUtil.isEmpty(user)) {
            throw new CommonException(UpmMessage.LOGIN_INVALID_CREDENTIALS);
        }
        TenantLoginPolicy policy = loginRiskHandler.check(user);
        if (PasswordDigest.isValid(password) && BCrypt.checkpw(password, user.getPassword())) {
            loginRiskHandler.clear(user);
            return login(user, device, policy);
        }
        loginRiskHandler.recordFailure(user, policy);
        throw new CommonException(UpmMessage.LOGIN_INVALID_CREDENTIALS);
    }

    /** 第三方完成首步认证后，同样遵循租户策略和个人绑定。 */
    public LoginResponse login(User user, String device) {
        return login(user, device, policies.findByTenantId(user.getTenantId()));
    }

    private LoginResponse login(User user, String device, TenantLoginPolicy policy) {
        Long previous = RequestContextHolder.getTenantId();
        try {
            RequestContextHolder.setTenantId(user.getTenantId());
            checkAccess(user);
            return mfaHandler.login(user, device, policy, this::issueToken);
        } finally {
            RequestContextHolder.setTenantId(previous);
        }
    }

    public LoginResponse verify(MfaVerifyRequest request) {
        return mfaHandler.verifyLogin(request, this::checkAccess, this::issueToken);
    }

    private void checkAccess(User user) {
        Tenant tenant = tenantService.getById(user.getTenantId());
        if (ObjUtil.isEmpty(tenant) || CommonConst.NO.equals(tenant.getUsable())) {
            throw new CommonException(UpmMessage.LOGIN_TENANT_DISABLED);
        }
        Integer usable = user.getUsable();
        if (ObjUtil.isEmpty(usable) || CommonConst.NO.equals(usable)) {
            throw new CommonException(UpmMessage.LOGIN_ACCOUNT_DISABLED);
        }
        applicationAccessHandler.currentApplication();
    }

    /** 唯一的正式登录入口，二次验证未完成时禁止调用。 */
    private LoginResponse issueToken(User user, String device) {
        StpUtil.login(user.getId(), device);
        SaTokenInfo tokenInfo = StpUtil.getTokenInfo();
        LoginResponse response = BeanUtil.copyProperties(tokenInfo, LoginResponse.class);
        response.setName(user.getName());
        response.setLoginStatus(LoginStatus.SUCCESS);
        return response;
    }

    @Override
    public List<Long> getRoleIdListByUserId(Long loginId) {
        return userRoleService.findRoleListByUserId(loginId).stream()
                .map(Role::getId)
                .collect(Collectors.toList());
    }

    @Override
    public List<String> getRoleCodeListByUserId(Long loginId) {
        return userRoleService.findRoleListByUserId(loginId).stream()
                .map(Role::getRoleCode)
                .collect(Collectors.toList());
    }

    @Override
    public List<String> getPermissionList(Long loginId, String loginType) {
        return applicationAccessHandler.currentPermissions(loginId).stream()
                .map(Permission::getPermissionCode).filter(StrUtil::isNotBlank).distinct().toList();
    }

    @Override
    public List<String> getPermissionCodeListByRoleId(Long roleId) {
        Long appId = applicationAccessHandler.currentApplication().getId();
        return rolePermissionService.findPermissionListByRoleId(roleId).stream()
                .filter(permission -> appId.equals(permission.getAppId()))
                .filter(permission -> CommonConst.YES.equals(permission.getUsable()))
                .filter(permission -> StpUtil.getLoginDeviceType().equals(permission.getDevice()))
                .map(Permission::getPermissionCode).filter(StrUtil::isNotBlank).distinct().toList();
    }

    public void logout(Long userId) {
        sessions.logout(userId);
    }
}
