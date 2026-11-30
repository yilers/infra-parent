package io.github.yilers.notice.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

/** 当前租户的调用凭证与 SMTP 发件配置的关联，取消授权时物理删除。 */
@Data
@TableName("notice_mail_config_grant")
public class NoticeMailConfigGrant {
    @TableId(type = IdType.ASSIGN_ID)
    private Long id;
    private Long tenantId;
    private Long configId;
    private Long credentialId;
}
