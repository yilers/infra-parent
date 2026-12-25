package io.github.yilers.upm.request;

import com.fasterxml.jackson.annotation.JsonProperty;

import jakarta.validation.constraints.*;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 同步执行只接受服务端生成的预览编号及人工选择，不接受浏览器提供的员工身份。 */
public record OrgSyncRequest(
        @NotBlank @Size(max = 64) String previewId,
        @JsonProperty(access = JsonProperty.Access.WRITE_ONLY) @Size(max = 64) String password,
        Set<String> skipped,
        Map<String, String> mainDepartments) {
    public enum Mode {
        INSERT_ONLY,
        INSERT_UPDATE
    }

    public enum Rule {
        PINYIN,
        EMAIL_PREFIX,
        PHONE_DOMAIN,
        PHONE
    }

    /** 配置开关与第三方登录独立。 */
    public record Settings(
            @NotBlank @Size(max = 100) String externalOrgId,
            @NotNull Boolean enabled,
            @NotNull Integer version) {}

    /** 空的部门列表表示应用可见的全部组织，指定部门时包括其子树。 */
    public record Options(
            @NotNull Mode mode,
            @NotNull Rule rule,
            @NotNull Long parentId,
            @NotNull @Size(max = 100) List<@NotNull Long> roles,
            @NotNull @Size(max = 500) List<@NotBlank String> departments) {}
}
