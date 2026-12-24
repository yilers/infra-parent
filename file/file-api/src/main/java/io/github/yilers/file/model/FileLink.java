package io.github.yilers.file.model;

import io.swagger.v3.oas.annotations.media.Schema;

import java.time.LocalDateTime;

/** 浏览器可直接读取的链接。临时地址等同短期访问凭证，不应写入日志或业务表。 */
public record FileLink(
        @Schema(description = "文件编号") Long id,
        @Schema(description = "显示文件名") String fileName,
        @Schema(description = "预览类型，不支持预览时为空") String contentType,
        @Schema(description = "对象地址或相对 API 根目录的本地访问路径") String url,
        @Schema(description = "过期时间，永久地址为空") LocalDateTime expireTime) {}
