package io.github.yilers.upm.mapper;

import com.baomidou.mybatisplus.annotation.InterceptorIgnore;

import io.github.yilers.upm.entity.ApiCredentialPermission;
import io.github.yilers.web.mybatis.CustomMapper;

import org.apache.ibatis.annotations.Param;

import java.util.List;

/** 系统调用接口授权数据访问。默认保留租户过滤。 */
public interface ApiCredentialPermissionMapper extends CustomMapper<ApiCredentialPermission> {
    @InterceptorIgnore(tenantLine = "true")
    List<String> findForAuthentication(@Param("credentialId") Long credentialId, @Param("tenantId") Long tenantId);

    int deleteForCredential(@Param("credentialId") Long credentialId, @Param("tenantId") Long tenantId);
}
