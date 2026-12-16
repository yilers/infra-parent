package io.github.yilers.upm.response;

import io.swagger.v3.oas.annotations.media.Schema;

/** 验证器绑定资料，仅在当前绑定流程中展示。 */
@Schema(description = "验证器绑定资料，仅在当前绑定流程中展示")
public record MfaEnrollment(
        @Schema(description = "一次性绑定凭证") String challengeId,
        @Schema(description = "供手动录入的 Base32 密钥") String secret,
        @Schema(description = "供前端本地生成二维码的 otpauth 地址") String uri,
        @Schema(description = "是否需要同时修改初始密码") boolean changePassword) {
}
