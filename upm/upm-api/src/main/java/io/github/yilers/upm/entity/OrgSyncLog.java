package io.github.yilers.upm.entity;

import com.baomidou.mybatisplus.annotation.TableName;

import io.swagger.v3.oas.annotations.media.Schema;

import lombok.Data;

import java.time.LocalDateTime;

/** 组织同步批次，只记录执行选项和结果摘要。 */
@Data
@TableName("upm_org_sync_log")
public class OrgSyncLog {
    @Schema(description = "同步批次ID")
    private Long id;

    @Schema(description = "租户ID")
    private Long tenantId;

    @Schema(description = "第三方平台")
    private String platform;

    @Schema(description = "外部企业标识")
    private String externalOrgId;

    @Schema(description = "触发方式")
    private String triggerType;

    @Schema(description = "新增或新增并更新")
    private String syncMode;

    @Schema(description = "本次同步选项快照，不含密码")
    private String syncConfig;

    @Schema(description = "批次执行状态")
    private String status;

    @Schema(description = "总记录数")
    private Integer totalCount;

    @Schema(description = "已处理数")
    private Integer processedCount;

    @Schema(description = "新增部门数")
    private Integer deptAddCount;

    @Schema(description = "更新部门数")
    private Integer deptUpdateCount;

    @Schema(description = "新增员工数")
    private Integer userAddCount;

    @Schema(description = "更新员工数")
    private Integer userUpdateCount;

    @Schema(description = "跳过数")
    private Integer skipCount;

    @Schema(description = "失败数")
    private Integer failCount;

    @Schema(description = "失败或冲突摘要")
    private String errorMessage;

    @Schema(description = "开始时间")
    private LocalDateTime startTime;

    @Schema(description = "结束时间")
    private LocalDateTime endTime;

    @Schema(description = "操作人")
    private Long createId;

    @Schema(description = "创建时间")
    private LocalDateTime createTime;

    @Schema(description = "修改时间")
    private LocalDateTime updateTime;
}
