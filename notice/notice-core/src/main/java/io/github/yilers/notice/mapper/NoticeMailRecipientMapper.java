package io.github.yilers.notice.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;

import io.github.yilers.notice.entity.NoticeMailRecipient;

import org.apache.ibatis.annotations.Param;

import java.util.List;

/** 接收快照批量写入，只允许使用服务端构造的同租户记录。 */
public interface NoticeMailRecipientMapper extends BaseMapper<NoticeMailRecipient> {
    int insertBatch(@Param("rows") List<NoticeMailRecipient> rows);
}
