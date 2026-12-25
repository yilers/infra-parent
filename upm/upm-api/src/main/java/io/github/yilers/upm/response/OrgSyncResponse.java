package io.github.yilers.upm.response;

import io.github.yilers.upm.request.OrgSyncRequest.Options;

import java.util.List;

/** 仅暴露同步所需选项和预览结果，外部登录标识保留在服务端。 */
public record OrgSyncResponse(
        String externalOrgId,
        boolean enabled,
        Integer version,
        Options options,
        List<Item> parents,
        List<Item> roles) {
    public record Item(String id, String name) {}

    public record Preview(String previewId, int departmentCount, List<Row> rows) {}

    public record Row(
            String id,
            String name,
            String account,
            String action,
            List<String> departments,
            String mainDepartment) {}
}
