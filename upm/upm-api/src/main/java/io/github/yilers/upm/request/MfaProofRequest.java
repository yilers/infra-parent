package io.github.yilers.upm.request;

import io.swagger.v3.oas.annotations.media.Schema;

/** 敏感操作身份复核。 */
@Schema(description = "敏感操作身份复核")
public record MfaProofRequest(
        @Schema(description = "当前操作者的密码摘要") String password,
        @Schema(description = "已绑定时提供原动态码或恢复码") String code) {
}
