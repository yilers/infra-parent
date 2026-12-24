package io.github.yilers.infra.file;

import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.file.service.FileTenantProvider;
import io.github.yilers.upm.mapper.TenantMapper;

import lombok.RequiredArgsConstructor;

import org.springframework.stereotype.Component;

/** 文件模块只依赖租户状态契约，已停用或已删除的租户不可公开读取。 */
@Component
@RequiredArgsConstructor
public class UpmFileTenantProvider implements FileTenantProvider {
    private final TenantMapper tenantMapper;

    @Override
    public boolean isUsable(Long tenantId) {
        var tenant = tenantMapper.selectById(tenantId);
        return tenant != null && CommonConst.YES.equals(tenant.getUsable());
    }
}
