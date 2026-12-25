package io.github.yilers.upm.request;

import io.github.yilers.api.base.BaseOperateRequest;
import io.github.yilers.upm.enums.UserDisableTypeEnum;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 明确传入目标状态，避免重复点击导致账号重新启用。 */
@Data
@EqualsAndHashCode(callSuper = true)
public class UserStatusRequest extends BaseOperateRequest {
    @NotNull
    @Schema(description = "用户当前版本号")
    private Integer version;

    @NotNull
    @Min(0)
    @Max(1)
    @Schema(description = "1 正常，0 不可用")
    private Integer usable;

    @Schema(description = "不可用时必填，1 停用，2 离职，3 封禁")
    private UserDisableTypeEnum disableType;

    @Size(max = 500)
    @Schema(description = "封禁时必填，重新启用时清空")
    private String disableReason;
}
