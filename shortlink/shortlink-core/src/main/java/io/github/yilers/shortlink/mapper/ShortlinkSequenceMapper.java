package io.github.yilers.shortlink.mapper;

import org.apache.ibatis.annotations.Param;

/** 显式租户条件与插件共同约束，号段更新必须在独立事务中提交后才能使用。 */
public interface ShortlinkSequenceMapper {
    int initialize(
            @Param("namespaceId") Long namespaceId,
            @Param("tenantId") Long tenantId,
            @Param("step") int step);

    Long lockHighWatermark(@Param("namespaceId") Long namespaceId, @Param("tenantId") Long tenantId);

    int advance(
            @Param("namespaceId") Long namespaceId,
            @Param("tenantId") Long tenantId,
            @Param("previous") long previous,
            @Param("maximum") long maximum);
}
