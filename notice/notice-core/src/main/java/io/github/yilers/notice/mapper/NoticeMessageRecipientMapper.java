package io.github.yilers.notice.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;

import io.github.yilers.notice.entity.NoticeMessageRecipient;

import org.apache.ibatis.annotations.Param;

import java.util.List;

/** 接收快照批量写入，只允许使用服务端构造的同租户记录。 */
public interface NoticeMessageRecipientMapper extends BaseMapper<NoticeMessageRecipient> {
    record ReadCount(Long messageId, Long readCount) {}

    List<ReadCount> readCounts(@Param("ids") List<Long> ids);

    int insertBatch(@Param("rows") List<NoticeMessageRecipient> rows);
}
