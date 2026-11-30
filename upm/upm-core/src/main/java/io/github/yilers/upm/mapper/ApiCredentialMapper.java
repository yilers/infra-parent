package io.github.yilers.upm.mapper;

import com.baomidou.mybatisplus.annotation.InterceptorIgnore;

import io.github.yilers.upm.entity.ApiCredential;
import io.github.yilers.web.mybatis.CustomMapper;

import org.apache.ibatis.annotations.Param;

import java.time.LocalDateTime;

/** 系统调用凭证数据访问。默认保留租户过滤。 */
public interface ApiCredentialMapper extends CustomMapper<ApiCredential> {
    /** 仅认证入口按全局唯一Key定位租户，不能用于管理端查询。 */
    @InterceptorIgnore(tenantLine = "true")
    ApiCredential findForAuthentication(@Param("accessKey") String accessKey);

    int updateConfiguration(
            @Param("id") Long id,
            @Param("tenantId") Long tenantId,
            @Param("version") Integer version,
            @Param("name") String name,
            @Param("expireTime") LocalDateTime expireTime,
            @Param("rateLimit") Integer rateLimit,
            @Param("usable") Integer usable);

    /** 密钥重置只更新密文及版本，不改变调用方标识和现有授权。 */
    int resetSecret(
            @Param("id") Long id,
            @Param("tenantId") Long tenantId,
            @Param("version") Integer version,
            @Param("secretCipher") String secretCipher);
}
