package io.github.yilers.file.entity;

import com.baomidou.mybatisplus.annotation.*;

import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

/** 已确认的分片。 */
@Data
@TableName("file_part")
public class FilePart {

    @TableId(type = IdType.ASSIGN_ID)
    @Schema(description = "主键")
    private Long id;

    @Schema(description = "所属租户")
    private Long tenantId;

    @Schema(description = "上传任务")
    private Long taskId;

    @Schema(description = "分片序号")
    private Integer partNumber;

    @Schema(description = "实际字节数")
    private Long partSize;

    @Schema(description = "平台返回的ETag")
    private String etag;
}
