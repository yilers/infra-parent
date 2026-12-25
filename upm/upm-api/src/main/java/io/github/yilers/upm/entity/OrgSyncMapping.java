package io.github.yilers.upm.entity;

import com.baomidou.mybatisplus.annotation.TableName;

import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

import java.time.LocalDateTime;

/** 组织同步映射，独立于用户个人的登录绑定。 */
@Data
@TableName("upm_org_sync_mapping")
public class OrgSyncMapping {
    @Schema(description = "主键")
    private Long id;

    @Schema(description = "租户ID")
    private Long tenantId;

    @Schema(description = "第三方平台")
    private String platform;

    @Schema(description = "外部企业标识")
    private String externalOrgId;

    @Schema(description = "资源类型DEPT或USER")
    private String resourceType;

    @Schema(description = "外部部门或用户ID")
    private String externalId;

    @Schema(description = "本地部门或用户ID")
    private Long localId;

    @Schema(description = "最近同步时间")
    private LocalDateTime lastSyncTime;

    @Schema(description = "创建时间")
    private LocalDateTime createTime;

    @Schema(description = "修改时间")
    private LocalDateTime updateTime;
}
