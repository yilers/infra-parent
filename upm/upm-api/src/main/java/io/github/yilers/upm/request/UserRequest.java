package io.github.yilers.upm.request;

import io.github.yilers.api.validated.Update;
import io.github.yilers.api.permission.field.FieldPermission;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import jakarta.validation.groups.Default;
import lombok.Data;

import java.util.List;

@Data
public class UserRequest {

    @NotNull(message = "id不能为空", groups = Update.class)
    private Long id;

    @NotBlank(message = "账号不能为空")
    @Schema(description = "账号")
    private String account;
    @Schema(description = "昵称")
    private String nickname;
    @Schema(description = "密码的 SM3 摘要，小写十六进制")
    private String password;
    @NotNull(message = "部门id为空")
    @Schema(description = "部门id")
    private Long deptId;
    @Schema(description = "职位id")
    private Long positionId;
    @Schema(description = "姓名")
    private String name;
    @Schema(description = "性别 1-男 0-女")
    private Integer gender;
    @Schema(description = "头像")
    private String photo;
    @Schema(description = "身份证号")
    private String idCard;
    @Schema(description = "邮箱")
    @FieldPermission(resource = "system:user", resourceName = "用户资料", field = "email", fieldName = "邮箱")
    private String email;
    @Schema(description = "手机")
    @FieldPermission(resource = "system:user", resourceName = "用户资料", field = "phone", fieldName = "手机号")
    private String phone;

    @Size(max = 500, groups = {Default.class, Update.class})
    @Schema(description = "管理备注")
    private String remark;

    @Schema(description = "角色id列表")
    private List<Long> roleIdList;

    @NotNull(message = "版本号不能为空", groups = Update.class)
    @Schema(description = "乐观锁版本号，修改时必填")
    private Integer version;

}
