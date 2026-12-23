package io.github.yilers.file.entity;

import com.baomidou.mybatisplus.annotation.*;

import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

/** 外部调用凭证授权。 */
@Data
@TableName("file_config_grant")
public class FileConfigGrant {

    @TableId(type = IdType.ASSIGN_ID)
    @Schema(description = "主键")
    private Long id;

    @Schema(description = "所属租户")
    private Long tenantId;

    @Schema(description = "配置编号")
    private Long configId;

    @Schema(description = "凭证编号")
    private Long credentialId;
}
