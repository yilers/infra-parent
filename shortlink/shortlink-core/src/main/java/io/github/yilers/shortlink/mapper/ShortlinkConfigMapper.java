package io.github.yilers.shortlink.mapper;

import io.github.yilers.shortlink.entity.ShortlinkConfig;
import io.github.yilers.web.mybatis.CustomMapper;

import org.apache.ibatis.annotations.Param;

/** 短链配置数据访问。默认保留租户过滤。 */
public interface ShortlinkConfigMapper extends CustomMapper<ShortlinkConfig> {
    Long lockConfiguration(@Param("id") Long id, @Param("tenantId") Long tenantId);

    int updateConfiguration(
            @Param("id") Long id,
            @Param("tenantId") Long tenantId,
            @Param("version") Integer version,
            @Param("name") String name,
            @Param("urlTemplate") String urlTemplate,
            @Param("defaultValidSeconds") Long defaultValidSeconds,
            @Param("usable") Integer usable);
}
