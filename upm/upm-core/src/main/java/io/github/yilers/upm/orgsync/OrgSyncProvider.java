package io.github.yilers.upm.orgsync;

import io.github.yilers.upm.entity.ThirdAuthConfig;

import java.util.List;
import java.util.Optional;

/** 平台适配器只读取外部通讯录，不写本地组织、用户和角色。 */
public interface OrgSyncProvider {
    String platform();

    /** 支持自动发现的平台返回应用实际归属企业。其他平台由管理员手动填写。 */
    default Optional<String> organization(ThirdAuthConfig config) {
        return Optional.empty();
    }

    List<Department> departments(ThirdAuthConfig config);

    List<Member> members(ThirdAuthConfig config, List<Department> departments);

    /** 按父级在前的顺序返回。 */
    record Department(String id, String parentId, String name) {}

    /** 同一人可在多个部门出现。缺少明确主部门时由管理员确认。 */
    record Member(
            String externalId,
            String openId,
            String unionId,
            String name,
            String mobile,
            String email,
            String mainDepartment,
            List<String> departments) {}
}
