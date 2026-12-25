package io.github.yilers.upm.orgsync;

import static io.github.yilers.upm.config.ThirdAuthHttpConfig.THIRD_AUTH_REST_CLIENT;

import io.github.yilers.upm.entity.ThirdAuthConfig;
import io.github.yilers.upm.enums.ThirdAuthPlatformEnum;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.web.exception.CommonException;

import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import tools.jackson.databind.JsonNode;

import java.util.*;

/** 企业内部应用通讯录。调用失败直接中断预览，绝不把不可见人员解释为离职。 */
@Component
public class DingTalkOrgSyncProvider implements OrgSyncProvider {
    private static final String ROOT = "1";
    private static final int PAGE_SIZE = 100;
    private final RestClient client;

    public DingTalkOrgSyncProvider(@Qualifier(THIRD_AUTH_REST_CLIENT) RestClient client) {
        this.client = client;
    }

    @Override
    public String platform() {
        return ThirdAuthPlatformEnum.DING_TALK.getCode();
    }

    private String token(ThirdAuthConfig config) {
        try {
            JsonNode response =
                    client.post()
                            .uri("https://api.dingtalk.com/v1.0/oauth2/accessToken")
                            .body(
                                    Map.of(
                                            "appKey",
                                            config.getClientId(),
                                            "appSecret",
                                            config.getClientSecret()))
                            .retrieve()
                            .body(JsonNode.class);
            return required(response, "accessToken");
        } catch (RuntimeException ex) {
            // HTTP 异常可能包含凭证或带 access_token 的 URL，禁止直接向客户端透传。
            throw new CommonException(UpmMessage.SYNC_REMOTE);
        }
    }

    private JsonNode post(String path, String token, Map<String, Object> params) {
        try {
            JsonNode response =
                    client.post()
                            .uri(
                                    "https://oapi.dingtalk.com/topapi/v2/"
                                            + path
                                            + "?access_token={token}",
                                    token)
                            .body(params)
                            .retrieve()
                            .body(JsonNode.class);
            if (response.path("errcode").asInt(-1) == 0 && response.hasNonNull("result"))
                return response.get("result");
        } catch (RuntimeException ex) {
            throw new CommonException(UpmMessage.SYNC_REMOTE);
        }
        throw new CommonException(UpmMessage.SYNC_REMOTE);
    }

    @Override
    public List<Department> departments(ThirdAuthConfig config) {
        String token = token(config);
        JsonNode root = post("department/get", token, Map.of("dept_id", 1));
        List<Department> all = new ArrayList<>();
        all.add(new Department(ROOT, null, required(root, "name")));
        Set<String> seen = new HashSet<>(Set.of(ROOT));
        for (int i = 0; i < all.size(); i++) {
            String parent = all.get(i).id();
            JsonNode children =
                    post("department/listsub", token, Map.of("dept_id", Long.valueOf(parent)));
            if (!children.isArray()) throw new CommonException(UpmMessage.SYNC_REMOTE);
            for (JsonNode item : children) {
                String id = required(item, "dept_id");
                if (!seen.add(id)) throw new CommonException(UpmMessage.SYNC_REMOTE);
                all.add(new Department(id, parent, required(item, "name")));
            }
        }
        return all;
    }

    @Override
    public List<Member> members(ThirdAuthConfig config, List<Department> departments) {
        String token = token(config);
        Map<String, Member> result = new LinkedHashMap<>();
        for (Department dept : departments) {
            long cursor = 0;
            while (true) {
                JsonNode page =
                        post(
                                "user/list",
                                token,
                                Map.of(
                                        "dept_id",
                                        Long.valueOf(dept.id()),
                                        "cursor",
                                        cursor,
                                        "size",
                                        PAGE_SIZE));
                if (!page.path("list").isArray()) throw new CommonException(UpmMessage.SYNC_REMOTE);
                for (JsonNode item : page.get("list")) {
                    String id = required(item, "userid");
                    Member member =
                            result.computeIfAbsent(
                                    id,
                                    key ->
                                            new Member(
                                                    key,
                                                    null,
                                                    text(item, "unionid"),
                                                    required(item, "name"),
                                                    text(item, "mobile"),
                                                    text(item, "org_email"),
                                                    text(item, "main_dept_id"),
                                                    new ArrayList<>()));
                    if (!Objects.equals(member.unionId(), text(item, "unionid")))
                        throw new CommonException(UpmMessage.SYNC_REMOTE);
                    if (!member.departments().contains(dept.id()))
                        member.departments().add(dept.id());
                }
                if (!page.path("has_more").asBoolean(false)) break;
                long next = page.path("next_cursor").asLong(-1);
                if (next <= cursor) throw new CommonException(UpmMessage.SYNC_REMOTE);
                cursor = next;
            }
        }
        return List.copyOf(result.values());
    }

    private static String text(JsonNode item, String name) {
        if (!item.hasNonNull(name)) return "";
        JsonNode value = item.get(name);
        return value.isIntegralNumber() ? value.toString() : value.asString().strip();
    }

    private static String required(JsonNode item, String name) {
        String value = text(item, name);
        if (value.isBlank()) throw new CommonException(UpmMessage.SYNC_REMOTE);
        return value;
    }
}
