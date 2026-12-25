package io.github.yilers.upm.orgsync;

import io.github.yilers.upm.entity.ThirdAuthConfig;
import io.github.yilers.upm.enums.ThirdAuthPlatformEnum;
import io.github.yilers.upm.i18n.UpmAccessMessage;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.web.exception.CommonException;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.util.UriComponentsBuilder;
import tools.jackson.databind.JsonNode;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.function.Consumer;

import static io.github.yilers.upm.config.ThirdAuthHttpConfig.THIRD_AUTH_REST_CLIENT;

/** 飞书企业自建应用通讯录。应用凭证仅在本次读取中复用，不跨租户缓存。 */
@Component
public class FeiShuOrgSyncProvider implements OrgSyncProvider {

    private static final String API = "https://open.feishu.cn/open-apis";
    private static final String TOKEN = API + "/auth/v3/tenant_access_token/internal";
    private static final String TENANT = API + "/tenant/v2/tenant/query";
    private static final String CONTACT = API + "/contact/v3";
    private static final String ROOT = "0";
    private static final String DEPARTMENT_ID = "open_department_id";
    private static final String OPEN_ID = "open_id";
    private static final int PAGE_SIZE = 50;

    private final RestClient restClient;

    public FeiShuOrgSyncProvider(@Qualifier(THIRD_AUTH_REST_CLIENT) RestClient restClient) {
        this.restClient = restClient;
    }

    @Override
    public String platform() {
        return ThirdAuthPlatformEnum.FEI_SHU.getCode();
    }

    @Override
    public Optional<String> organization(ThirdAuthConfig config) {
        return Optional.of(connect(config).tenantKey());
    }

    /** 先确认凭证归属，防止变更应用后将其他企业的数据写入已有映射。 */
    private Directory connect(ThirdAuthConfig config) {
        Directory directory;
        try {
            JsonNode response = restClient.post().uri(TOKEN).contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("app_id", config.getClientId(), "app_secret", config.getClientSecret()))
                    .retrieve().body(JsonNode.class);
            String token = required(success(response), "tenant_access_token");
            JsonNode tenant = get(TENANT, token).path("tenant");
            String key = required(tenant, "tenant_key");
            directory = new Directory(token, key, text(tenant, "name"));
        } catch (RuntimeException exception) {
            throw new CommonException(UpmAccessMessage.THIRD_FEISHU_ORG_FAILED);
        }
        if (config.getExternalOrgId() != null && !directory.tenantKey().equals(config.getExternalOrgId())) {
            throw new CommonException(UpmAccessMessage.THIRD_FEISHU_ORG_MISMATCH);
        }
        return directory;
    }

    @Override
    public List<Department> departments(ThirdAuthConfig config) {
        Directory directory = connect(config);
        List<Department> result = new ArrayList<>();
        Set<String> visited = new HashSet<>();
        visited.add(ROOT);
        result.add(new Department(ROOT, null, directory.name().isBlank() ? directory.tenantKey() : directory.name()));
        // 按层遍历直属子部门，确保创建本地部门时父级映射已经存在。
        for (int index = 0; index < result.size(); index++) {
            String parent = result.get(index).id();
            var url = UriComponentsBuilder.fromUriString(CONTACT).pathSegment("departments", parent, "children");
            pages(directory.token(), url, item -> {
                String id = required(item, DEPARTMENT_ID);
                if (visited.add(id)) {
                    result.add(new Department(id, parent, required(item, "name")));
                }
            });
        }
        return result;
    }

    @Override
    public List<Member> members(ThirdAuthConfig config, List<Department> departments) {
        Directory directory = connect(config);
        Map<String, Member> members = new LinkedHashMap<>();
        for (Department department : departments) {
            var url = UriComponentsBuilder.fromUriString(CONTACT + "/users/find_by_department")
                    .queryParam("department_id", department.id()).queryParam("user_id_type", OPEN_ID);
            pages(directory.token(), url, user -> collect(members, department.id(), user));
        }
        return List.copyOf(members.values());
    }

    /** 用同一应用的 open_id 对齐网页登录。仅合并本次选择范围内的部门，不推断离职。 */
    private void collect(Map<String, Member> members, String department, JsonNode user) {
        JsonNode status = user.path("status");
        if (status.path("is_resigned").asBoolean(false) || status.path("is_frozen").asBoolean(false)
                || status.path("is_exited").asBoolean(false) || !status.path("is_activated").asBoolean(true)) {
            return;
        }
        String id = required(user, OPEN_ID);
        String union = text(user, "union_id");
        Member previous = members.get(id);
        List<String> ids = new ArrayList<>();
        String primary = "";
        if (previous != null) {
            ids.addAll(previous.departments());
            primary = previous.mainDepartment();
            if (previous.unionId() != null) {
                if (!union.isEmpty() && !previous.unionId().equals(union)) {
                    throw new CommonException(UpmMessage.SYNC_REMOTE);
                }
                union = previous.unionId();
            }
        }
        if (!ids.contains(department)) {
            ids.add(department);
        }
        for (JsonNode order : user.path("orders")) {
            if (order.path("is_primary").asBoolean(false)) {
                primary = text(order, "department_id");
                break;
            }
        }
        members.put(id, new Member(id, id, union.isEmpty() ? null : union, required(user, "name"),
                text(user, "mobile"), text(user, "enterprise_email"), primary, List.copyOf(ids)));
    }

    /** 两类通讯录接口共用游标分页。游标缺失或重复时终止，避免产生不完整的预览。 */
    private void pages(String token, UriComponentsBuilder url, Consumer<JsonNode> consumer) {
        url.queryParam("department_id_type", DEPARTMENT_ID).queryParam("page_size", PAGE_SIZE);
        Set<String> cursors = new HashSet<>();
        String cursor = null;
        do {
            String uri = cursor == null ? url.toUriString() : url.cloneBuilder()
                    .queryParam("page_token", "{cursor}").encode().buildAndExpand(cursor).toUriString();
            JsonNode data = get(uri, token);
            if (!data.isObject() || (data.hasNonNull("items") && !data.path("items").isArray())) {
                throw new CommonException(UpmMessage.SYNC_REMOTE);
            }
            for (JsonNode item : data.path("items")) {
                consumer.accept(item);
            }
            if (!data.path("has_more").asBoolean(false)) {
                return;
            }
            cursor = required(data, "page_token");
        } while (cursors.add(cursor));
        throw new CommonException(UpmMessage.SYNC_REMOTE);
    }

    private JsonNode get(String uri, String token) {
        try {
            return success(restClient.get().uri(java.net.URI.create(uri))
                    .headers(headers -> headers.setBearerAuth(token)).retrieve().body(JsonNode.class)).path("data");
        } catch (RuntimeException exception) {
            throw new CommonException(UpmMessage.SYNC_REMOTE);
        }
    }

    private JsonNode success(JsonNode response) {
        if (response == null || response.path("code").asInt(-1) != 0) {
            throw new CommonException(UpmMessage.SYNC_REMOTE);
        }
        return response;
    }

    private String required(JsonNode source, String field) {
        String value = text(source, field);
        if (value.isEmpty()) {
            throw new CommonException(UpmMessage.SYNC_REMOTE);
        }
        return value;
    }

    private String text(JsonNode source, String field) {
        return source.hasNonNull(field) ? source.get(field).asString().strip() : "";
    }

    private record Directory(String token, String tenantKey, String name) {}
}
