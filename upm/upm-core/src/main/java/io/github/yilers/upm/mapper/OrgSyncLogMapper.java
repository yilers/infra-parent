package io.github.yilers.upm.mapper;

import io.github.yilers.upm.entity.OrgSyncLog;
import io.github.yilers.web.mybatis.CustomMapper;

/** 组织同步数据访问，沿用当前租户隔离。 */
public interface OrgSyncLogMapper extends CustomMapper<OrgSyncLog> {}
