package io.github.yilers.notice.mapper;

import com.baomidou.mybatisplus.annotation.InterceptorIgnore;

import org.apache.ibatis.annotations.Param;

import java.time.LocalDateTime;
import java.util.List;

import java.time.LocalDateTime;

/** 仅用于可信的后台跨租户扫描，执行任务时恢复所属租户的上下文。 */
public interface NoticeTaskMapper {
    /** 扫描只返回任务定位信息，正文和收件记录在执行阶段读取。 */
    record Task(Long id, Long tenantId, String kind) {}

    /** 查找已到期且可领取租约的站内通知。 */
    @InterceptorIgnore(tenantLine = "true")
    List<Task> dueMessages(@Param("now") LocalDateTime now);

    /** 查找可处理的邮件任务，包括已到重试时间的任务。 */
    @InterceptorIgnore(tenantLine = "true")
    List<Task> dueMails(@Param("now") LocalDateTime now);
}
