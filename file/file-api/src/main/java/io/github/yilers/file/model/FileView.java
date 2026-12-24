package io.github.yilers.file.model;

import io.github.yilers.file.entity.FileInfo;
import io.swagger.v3.oas.annotations.media.Schema;

import lombok.*;

/** 文件列表与详情。对象路径和存储桶仅在有下载授权的详情请求中填充。 */
@Getter
@Setter
public class FileView extends FileInfo {
    @Schema(description = "存储平台编号")
    private Long platformId;

    @Schema(description = "存储平台名称")
    private String platformName;

    @Schema(description = "访问方式")
    private FileAccessMode accessMode;

    @Schema(description = "桶名称")
    private String bucket;

    @Schema(description = "存储相对路径")
    private String objectKey;

    @Schema(description = "上传人姓名")
    private String uploader;

    @Schema(description = "文件分类")
    public FileCategory getCategory() {
        return FileCategory.of(getFileName());
    }
}
