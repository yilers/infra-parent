package io.github.yilers.file.service;

/** 本地公开访问由宿主校验租户状态，匿名请求不能依赖登录上下文。 */
@FunctionalInterface
public interface FileTenantProvider {
    boolean isUsable(Long tenantId);
}
