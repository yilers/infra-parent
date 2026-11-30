package io.github.yilers.notice.mapper;

import com.baomidou.mybatisplus.extension.plugins.pagination.Page;

import io.github.yilers.notice.model.NoticeInboxItem;

import org.apache.ibatis.annotations.Param;

import java.time.LocalDateTime;
import java.util.List;

/** 个人收件箱查询，发布成功后才可见；租户与接收用户两层约束均不可省略。 */
public interface NoticeInboxMapper {
    record UnreadCount(String messageType, Long unreadCount) {}

    List<NoticeInboxItem> page(
            Page<NoticeInboxItem> page,
            @Param("tenantId") Long tenantId,
            @Param("userId") Long userId,
            @Param("type") String type,
            @Param("unread") Boolean unread);

    NoticeInboxItem detail(@Param("tenantId") Long tenantId, @Param("userId") Long userId, @Param("id") Long id);

    List<UnreadCount> unread(@Param("tenantId") Long tenantId, @Param("userId") Long userId);

    int readAll(
            @Param("tenantId") Long tenantId,
            @Param("userId") Long userId,
            @Param("now") LocalDateTime now);
}
