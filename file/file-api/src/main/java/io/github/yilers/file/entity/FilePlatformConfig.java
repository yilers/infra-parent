package io.github.yilers.file.entity;

import com.baomidou.mybatisplus.annotation.*;
import com.fasterxml.jackson.annotation.JsonIgnore;

import io.github.yilers.file.model.FileAccessMode;
import io.github.yilers.file.model.StorageKind;
import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

import java.time.LocalDateTime;

/** 存储平台。 */
@Data
@TableName("file_platform_config")
public class FilePlatformConfig {

    @TableId(type = IdType.ASSIGN_ID)
    @Schema(description = "主键")
    private Long id;

    @Schema(description = "所属租户")
    private Long tenantId;

    @Schema(description = "平台名称")
    private String name;

    @Schema(description = "LOCAL或S3")
    private StorageKind kind;

    @Schema(description = "文件访问方式，默认私有；公开访问仅适用于已配置匿名读取的 S3 桶")
    private FileAccessMode accessMode;

    @Schema(description = "服务端地址")
    private String endpoint;

    @Schema(description = "浏览器签名地址")
    private String signEndpoint;

    @Schema(description = "存储桶")
    private String bucket;

    @Schema(description = "区域")
    private String region;

    @Schema(description = "访问标识")
    private String accessKey;

    @JsonIgnore
    @lombok.ToString.Exclude
    @Schema(description = "加密凭证")
    private String secretCipher;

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
