package io.github.yilers.file.entity;

import com.baomidou.mybatisplus.annotation.*;
import com.fasterxml.jackson.annotation.JsonIgnore;

import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

import java.time.LocalDateTime;

/** 物理文件。 */
@Data
@TableName("file_storage")
public class FileStorage {

    @TableId(type = IdType.ASSIGN_ID)
    @Schema(description = "主键")
    private Long id;

    @Schema(description = "所属租户")
    private Long tenantId;

    @Schema(description = "平台编号")
    private Long platformId;

    @JsonIgnore
    @lombok.ToString.Exclude
    @Schema(description = "对象路径")
    private String objectKey;

    @Schema(description = "实际字节数")
    private Long fileSize;

    @Schema(description = "校验摘要")
    private String sha256;

    @Version
    @Schema(description = "乐观锁版本")
    private Integer version;

    @Schema(description = "创建人")
    private Long createId;

    @Schema(description = "创建时间")
    private LocalDateTime createTime;

    @Schema(description = "更新时间")
    private LocalDateTime updateTime;
}
