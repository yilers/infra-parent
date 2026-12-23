package io.github.yilers.file.entity;

import com.baomidou.mybatisplus.annotation.*;
import com.fasterxml.jackson.annotation.JsonIgnore;

import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

import java.time.LocalDateTime;

/** 跨请求上传任务。 */
@Data
@TableName("file_task")
public class FileTask {

    @TableId(type = IdType.ASSIGN_ID)
    @Schema(description = "主键")
    private Long id;

    @Schema(description = "所属租户")
    private Long tenantId;

    @Schema(description = "上传配置")
    private Long configId;

    @Schema(description = "平台编号")
    private Long platformId;

    @Schema(description = "文件名称")
    private String fileName;

    @JsonIgnore
    @lombok.ToString.Exclude
    @Schema(description = "对象路径")
    private String objectKey;

    @Schema(description = "声明大小")
    private Long fileSize;

    @Schema(description = "文件摘要")
    private String sha256;

    @Schema(description = "实际上传方式")
    private String mode;

    @Schema(description = "分片大小")
    private Long partSize;

    @JsonIgnore
    @lombok.ToString.Exclude
    @Schema(description = "平台分片会话")
    private String uploadId;

    @Schema(description = "任务状态")
    private String status;

    @Schema(description = "过期时间")
    private LocalDateTime expireTime;

    @Schema(description = "完成后的文件")
    private Long fileId;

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
}
