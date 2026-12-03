package io.github.yilers.sso.client;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonInclude;

import java.util.List;
import java.util.Map;

/** 换票时取得的当前应用权限快照。相同结构用于本地会话和 /sso/current 响应。 */
@JsonIgnoreProperties(ignoreUnknown = true)
public record UpmSsoLoginContext(
        Application application,
        User user,
        List<Role> roles,
        List<Map<String, Object>> menus,
        List<String> permissions,
        @JsonInclude(JsonInclude.Include.ALWAYS) List<Long> dataScope) {

    public UpmSsoLoginContext {
        roles = roles == null ? List.of() : List.copyOf(roles);
        menus = menus == null ? List.of() : List.copyOf(menus);
        permissions = permissions == null ? List.of() : List.copyOf(permissions);
        // null 表示全部数据范围，必须保留和空集合的区别。
        dataScope = dataScope == null ? null : List.copyOf(dataScope);
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Application(
            String clientId, Long tenantId, String tenantCode, String tenantName, String tenantLogo,
            String applicationCode, String applicationName, String applicationLogo, String homeUrl) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record User(
            Long id, String account, String nickname, String name, String photo, Long deptId, Long positionId) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Role(Long id, String code, String name, Integer dataScope) {}
}
