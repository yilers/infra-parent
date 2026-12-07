package io.github.yilers.upm.mapper;

import io.github.yilers.upm.entity.DeptLeader;
import io.github.yilers.upm.response.DeptLeaderResponse;
import io.github.yilers.web.mybatis.CustomMapper;
import org.apache.ibatis.annotations.Param;

import java.time.LocalDate;
import java.util.List;

/**
 * 部门主管任职记录 Mapper。
 */
public interface DeptLeaderMapper extends CustomMapper<DeptLeader> {

    /** 批量查询指定日期仍在任的主管展示信息。 */
    List<DeptLeaderResponse> findCurrentResponsesByUserIds(@Param("userIds") List<Long> userIds,
                                                          @Param("today") LocalDate today);
}
