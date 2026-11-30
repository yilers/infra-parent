package io.github.yilers.notice.request;

import com.fasterxml.jackson.annotation.JsonFormat;
import io.github.yilers.notice.model.NoticeTarget;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDateTime;

/** 外部系统向凭证所属租户发布站内通知。 */
@Schema(description = "外部系统发布站内通知")
public record ExternalMessageRequest(
        @NotBlank @Size(max = 200) @Schema(description = "标题") String title,
        @NotBlank @Schema(description = "正文") String content,
        @Schema(description = "正文格式：TEXT、HTML、MARKDOWN；默认 TEXT") String contentType,
        @Schema(description = "分类：ANNOUNCEMENT、APPROVAL、BUSINESS；普通入口默认 BUSINESS") String messageType,
        @NotNull @Schema(description = "接收范围；全员公告必须显式传 all=true") NoticeTarget target,
        @Size(max = 1000) @Schema(description = "站内跳转路径，如 /flow/todo") String actionUrl,
        @Size(max = 100) @Schema(description = "来源业务类型") String businessType,
        @Size(max = 128) @Schema(description = "业务 ID 或批次号") String businessId,
        @NotBlank @Size(max = 128) @Schema(description = "该凭证下的请求幂等号") String requestId,
        @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
        @Schema(description = "北京时间，留空表示立即异步发布") LocalDateTime scheduledTime) {}
