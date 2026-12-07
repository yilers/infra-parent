package io.github.yilers.upm.entity;

import com.baomidou.mybatisplus.annotation.FieldFill;
import io.github.yilers.api.permission.field.FieldMaskRule;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableName;
import com.baomidou.mybatisplus.spring.activerecord.Model;
import io.swagger.v3.oas.annotations.media.Schema;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 角色字段授权关联；取消授权直接物理删除，由角色版本控制并发保存。 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("upm_role_field")
public class RoleField extends Model<RoleField> {
    @TableField(value = "tenant_id", fill = FieldFill.INSERT)
    @Schema(description = "所属租户ID")
    private Long tenantId;
    @Schema(description = "角色ID")
    private Long roleId;
    @Schema(description = "字段目录ID")
    private Long fieldId;
    @Schema(description = "限制方式 MASKED/HIDDEN；无记录表示完整可见")
    private String viewMode;
    @Schema(description = "部分隐藏的遮盖方式")
    private FieldMaskRule.Mode maskMode;
    @Schema(description = "遮盖起始位")
    private Integer maskStart;
    @Schema(description = "遮盖结束位")
    private Integer maskEnd;
    @Schema(description = "中间遮盖位数")
    private Integer maskCount;
}
