package io.github.yilers.shortlink.mapper;

import io.github.yilers.shortlink.entity.ShortlinkLink;
import io.github.yilers.web.mybatis.CustomMapper;

import org.apache.ibatis.annotations.Param;

import java.time.LocalDateTime;

/** 短链记录数据访问。默认保留租户过滤。 */
public interface ShortlinkLinkMapper extends CustomMapper<ShortlinkLink> {
    long requestExists(
            @Param("configId") Long configId,
            @Param("tenantId") Long tenantId,
            @Param("requestId") String requestId);

    long codeExists(
            @Param("namespaceId") Long namespaceId,
            @Param("tenantId") Long tenantId,
            @Param("code") String code);

    int renew(
            @Param("id") Long id,
            @Param("tenantId") Long tenantId,
            @Param("version") Integer version,
            @Param("expireTime") LocalDateTime expireTime);

    int markDeleted(@Param("id") Long id, @Param("tenantId") Long tenantId, @Param("version") Integer version);
}
