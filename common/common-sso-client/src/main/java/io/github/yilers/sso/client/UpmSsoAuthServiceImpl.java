package io.github.yilers.sso.client;

import cn.dev33.satoken.stp.StpUtil;
import io.github.yilers.auth.AuthService;
import lombok.RequiredArgsConstructor;

import java.util.List;

/** 供 common-auth 的 Sa-Token 适配器读取当前业务 token 对应的角色和权限。 */
@RequiredArgsConstructor
public class UpmSsoAuthServiceImpl implements AuthService {
    private final UpmSsoClientService sessions;

    @Override
    public List<Long> getRoleIdListByUserId(Long loginId) {
        return roles(loginId).stream().map(UpmSsoLoginContext.Role::id).toList();
    }

    @Override
    public List<String> getRoleCodeListByUserId(Long loginId) {
        return roles(loginId).stream().map(UpmSsoLoginContext.Role::code).toList();
    }

    @Override
    public List<String> getPermissionList(Long loginId, String loginType) {
        if (!StpUtil.getStpLogic().getLoginType().equals(loginType)) {
            return List.of();
        }
        UpmSsoLoginContext context = sessions.current();
        return context.user().id().equals(loginId) ? context.permissions() : List.of();
    }

    @Override
    public List<String> getPermissionCodeListByRoleId(Long roleId) {
        // UPM 下发的是用户在当前应用的合并权限，没有单角色权限映射。
        return List.of();
    }

    private List<UpmSsoLoginContext.Role> roles(Long loginId) {
        UpmSsoLoginContext context = sessions.current();
        return context.user().id().equals(loginId) ? context.roles() : List.of();
    }
}
