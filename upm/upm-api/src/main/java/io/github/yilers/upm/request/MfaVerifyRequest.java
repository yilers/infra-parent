package io.github.yilers.upm.request;

import io.swagger.v3.oas.annotations.media.Schema;

/** 完成二次验证或绑定。 */
@Schema(description = "完成二次验证或绑定")
public record MfaVerifyRequest(
        @Schema(description = "当前临时凭证") String challengeId,
        @Schema(description = "六位动态码或恢复码") String code,
        @Schema(description = "首次绑定需要修改初始密码时提供新密码摘要") String newPassword) {
}
