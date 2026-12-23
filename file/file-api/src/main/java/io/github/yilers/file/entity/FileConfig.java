package io.github.yilers.file.entity;

import com.baomidou.mybatisplus.annotation.*;

import io.github.yilers.file.model.Upload.Channel;
import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

import java.time.LocalDateTime;

/** 租户上传规则。 */
@Data
@TableName("file_config")
public class FileConfig {

    @TableId(type = IdType.ASSIGN_ID)
    @Schema(description = "主键")
    private Long id;

    @Schema(description = "所属租户")
    private Long tenantId;

    @Schema(description = "配置名称")
    private String name;

    @Schema(description = "配置编码")
    private String code;

    @Schema(description = "平台编号")
    private Long platformId;

    @Schema(description = "目录前缀")
    private String prefix;

    @Schema(description = "允许的扩展名")
    private String extensions;

    @Schema(description = "上传通道")
    private Channel mode;

    @Schema(description = "默认配置")
    private Integer isDefault;

    @Schema(description = "文件上限")
    private Long maxBytes;

    @Schema(description = "允许秒传")
    private Integer instant;

    @Schema(description = "链接有效秒数")
    private Integer ttlSeconds;

    @Schema(description = "启用状态")
    private Integer usable;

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
