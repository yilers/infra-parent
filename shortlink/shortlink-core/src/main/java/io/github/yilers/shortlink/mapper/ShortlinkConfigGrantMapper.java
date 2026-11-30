package io.github.yilers.shortlink.mapper;

import io.github.yilers.shortlink.entity.ShortlinkConfigGrant;
import io.github.yilers.web.mybatis.CustomMapper;

import org.apache.ibatis.annotations.Param;

/** 短链配置调用授权数据访问。默认保留租户过滤。 */
public interface ShortlinkConfigGrantMapper extends CustomMapper<ShortlinkConfigGrant> {
    int deleteForConfig(@Param("id") Long id, @Param("tenantId") Long tenantId);
}
