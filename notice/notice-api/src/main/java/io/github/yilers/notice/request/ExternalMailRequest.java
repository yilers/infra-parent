package io.github.yilers.notice.request;

import com.fasterxml.jackson.annotation.JsonFormat;
import io.github.yilers.notice.model.MailReceiver;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

/** 外部系统按编码选择发件配置和模板。每个收件人使用独立邮件投递。 */
@Schema(description = "外部系统提交邮件")
public record ExternalMailRequest(
        @NotBlank @Size(max = 100) @Schema(description = "已授权的发件配置编码") String configCode,
        @Size(max = 100) @Schema(description = "模板编码；为空时提供主题和正文") String templateCode,
        @Size(max = 500) @Schema(description = "直接发送的邮件主题") String subject,
        @Schema(description = "直接发送的正文，格式默认 TEXT") String content,
        @Schema(description = "直接发送的正文格式：TEXT、HTML、MARKDOWN") String contentType,
        @Schema(description = "模板公共变量，收件人的个人变量可覆盖") Map<String, String> params,
        @NotEmpty @Schema(description = "收件邮箱及可选个人变量，userId 留空")
                List<@NotNull MailReceiver> recipients,
        @Size(max = 100) @Schema(description = "来源业务类型") String businessType,
        @Size(max = 128) @Schema(description = "业务 ID 或批次号") String businessId,
        @NotBlank @Size(max = 128) @Schema(description = "该凭证下的请求幂等号") String requestId,
        @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
        @Schema(description = "北京时间，留空表示立即异步发送") LocalDateTime scheduledTime) {}
