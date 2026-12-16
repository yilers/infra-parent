package io.github.yilers.upm.response;

import io.swagger.v3.oas.annotations.media.Schema;

import java.time.LocalDateTime;

/** 当前账号的验证器状态。 */
@Schema(description = "当前账号的验证器状态")
public record MfaStatus(
        @Schema(description = "是否已绑定") boolean bound,
        @Schema(description = "是否强制绑定") boolean required,
        @Schema(description = "最近一次绑定时间") LocalDateTime bindTime,
        @Schema(description = "剩余一次性恢复码数量") int remaining) {
}
