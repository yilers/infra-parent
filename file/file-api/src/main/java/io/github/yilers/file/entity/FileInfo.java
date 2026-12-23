package io.github.yilers.file.entity;

import com.baomidou.mybatisplus.annotation.*;

import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

import java.time.LocalDateTime;

/** 逻辑文件。 */
@Data
@TableName("file_info")
public class FileInfo {

    @TableId(type = IdType.ASSIGN_ID)
    @Schema(description = "主键")
    private Long id;

    @Schema(description = "所属租户")
    private Long tenantId;

    @Schema(description = "物理文件")
    private Long storageId;

    @Schema(description = "上传配置")
    private Long configId;

    @Schema(description = "展示名称")
    private String fileName;

    @Schema(description = "实际字节数")
    private Long fileSize;

    @Schema(description = "校验摘要")
    private String sha256;

    @Schema(description = "实际上传方式")
    private String mode;

    @Schema(description = "外部调用凭证")
    private Long credentialId;

    @Schema(description = "外部幂等标识")
    private String requestId;

    @Version
    @Schema(description = "乐观锁版本")
    private Integer version;

    @Schema(description = "创建人")
    private Long createId;

    @Schema(description = "创建时间")
    private LocalDateTime createTime;

    @Schema(description = "更新时间")
    private LocalDateTime updateTime;

    @TableLogic
    @Schema(description = "逻辑删除")
    private Integer deleted;
}
