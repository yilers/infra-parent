package io.github.yilers.upm.response;

import io.github.yilers.api.permission.field.FieldPermission;
import io.swagger.v3.oas.annotations.media.Schema;

/** 用户管理专用响应；登录、个人中心及用户缓存仍使用未标记的UserInfoResponse。 */
@Schema(description = "用户管理响应，手机号和邮箱按字段权限显示")
public class UserManagementResponse extends UserInfoResponse {
    @Override
    @FieldPermission(resource = "system:user", resourceName = "用户资料", field = "phone", fieldName = "手机号")
    public String getPhone() {
        return super.getPhone();
    }

    @Override
    @FieldPermission(resource = "system:user", resourceName = "用户资料", field = "email", fieldName = "邮箱")
    public String getEmail() {
        return super.getEmail();
    }
}
