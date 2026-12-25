package io.github.yilers.upm.handler;

import io.github.yilers.upm.entity.ThirdAuthConfig;
import io.github.yilers.upm.entity.UserThird;
import io.github.yilers.upm.orgsync.FeiShuOrgSyncProvider;
import io.github.yilers.upm.orgsync.OrgSyncProvider.Department;
import io.github.yilers.upm.service.UserThirdService;
import io.github.yilers.upm.thirdauth.FeiShuThirdAuthProvider;
import io.github.yilers.upm.thirdauth.ThirdAuthIdentityResolver;
import io.github.yilers.web.exception.CommonException;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.*;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

/** 使用模拟开放平台校验网页登录和通讯录的身份对应关系，不依赖真实企业凭证。 */
class FeiShuProviderTest {
    private static final String API = "https://open.feishu.cn/open-apis";
    private static final String USERS = API + "/contact/v3/users/find_by_department?department_id=";
    private static final String QUERY = "department_id_type=open_department_id&page_size=50";
    private final RestClient.Builder builder = RestClient.builder();
    private final MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
    private final RestClient client = builder.build();
    private final ThirdAuthConfig config = new ThirdAuthConfig();

    FeiShuProviderTest() {
        config.setClientId("app");
        config.setClientSecret("secret");
        config.setRedirectUri("https://example.org/third-auth-callback.html");
        config.setExternalOrgId("company");
    }

    private void get(String uri, String token, String data) {
        server.expect(requestTo(uri)).andExpect(header("Authorization", "Bearer " + token))
                .andRespond(withSuccess("{\"code\":0,\"data\":" + data + "}", MediaType.APPLICATION_JSON));
    }

    private void connect() {
        server.expect(requestTo(API + "/auth/v3/tenant_access_token/internal"))
                .andRespond(withSuccess("""
                        {"code":0,"tenant_access_token":"app-token"}
                        """, MediaType.APPLICATION_JSON));
        get(API + "/tenant/v2/tenant/query", "app-token", """
                {"tenant":{"tenant_key":"company","name":"企业"}}
                """);
    }

    private void login(String tenant) {
        server.expect(requestTo(API + "/authen/v2/oauth/token"))
                .andRespond(withSuccess("{\"access_token\":\"user-token\"}", MediaType.APPLICATION_JSON));
        get(API + "/authen/v1/user_info", "user-token", """
                {"tenant_key":"%s","open_id":"ou_1","name":"张三"}
                """.formatted(tenant));
    }

    @Test
    void authorizesWithoutUnionIdAndChecksTenant() {
        var provider = new FeiShuThirdAuthProvider(client);
        String url = provider.buildAuthorizeUrl(config, "state1");
        assertTrue(url.contains("redirect_uri=https%3A%2F%2Fexample.org%2Fthird-auth-callback.html"));
        assertTrue(url.contains("state=state1"));
        assertFalse(url.contains(config.getClientSecret()));
        login("company");
        login("other");
        var user = provider.exchangeUserIdentity(config, "code");
        assertEquals("ou_1", user.openId());
        assertNull(user.unionId());
        assertThrows(CommonException.class, () -> provider.exchangeUserIdentity(config, "another"));
        server.verify();
    }

    @Test
    void rejectsDifferentDirectoryBeforeReadingContacts() {
        connect();
        config.setExternalOrgId("another");
        assertThrows(CommonException.class, () -> new FeiShuOrgSyncProvider(client).departments(config));
        server.verify();
    }

    @Test
    void readsDepartmentsAndMergesOnlySelectedMemberships() {
        connect();
        String base = API + "/contact/v3/departments/";
        get(base + "0/children?" + QUERY, "app-token", """
                {"items":[{"open_department_id":"od_1","name":"技术部"}],"has_more":false}
                """);
        get(base + "od_1/children?" + QUERY, "app-token", "{\"has_more\":false}");
        connect();
        String suffix = "&user_id_type=open_id&" + QUERY;
        get(USERS + "0" + suffix, "app-token", """
                {"items":[{"open_id":"ou_1","name":"张三"}],"has_more":true,"page_token":"a+b"}
                """);
        get(USERS + "0" + suffix + "&page_token=a%2Bb", "app-token", """
                {"items":[{"status":{"is_resigned":true}}],"has_more":false}
                """);
        get(USERS + "od_1" + suffix, "app-token", """
                {"items":[{"open_id":"ou_1","name":"张三","orders":[{"is_primary":true,"department_id":"od_1"}]}]}
                """);
        var provider = new FeiShuOrgSyncProvider(client);
        var departments = provider.departments(config);
        assertEquals(List.of(new Department("0", null, "企业"), new Department("od_1", "0", "技术部")), departments);
        var members = provider.members(config, departments);
        assertEquals(1, members.size());
        var member = members.getFirst();
        assertEquals("ou_1", member.openId());
        assertNull(member.unionId());
        assertEquals(List.of("0", "od_1"), member.departments());
        assertEquals("od_1", member.mainDepartment());
        server.verify();
    }

    @Test
    void rejectsRepeatedCursorInsteadOfReturningPartialDirectory() {
        connect();
        String url = API + "/contact/v3/departments/0/children?" + QUERY;
        String page = """
                {"items":[],"has_more":true,"page_token":"same"}
                """;
        get(url, "app-token", page);
        get(url + "&page_token=same", "app-token", page);
        assertThrows(CommonException.class, () -> new FeiShuOrgSyncProvider(client).departments(config));
        server.verify();
    }

    @Test
    void refusesConflictingBindings() {
        UserThirdService service = mock(UserThirdService.class);
        var resolver = new ThirdAuthIdentityResolver(service);
        UserThird first = new UserThird();
        first.setUserId(1L);
        UserThird second = new UserThird();
        second.setUserId(2L);
        when(service.findByOpenIdAndPlatform("open", "feiShu")).thenReturn(first);
        when(service.findByUnionIdAndPlatform("union", "feiShu")).thenReturn(second);
        assertSame(first, resolver.resolve("feiShu", "open", null));
        assertSame(second, resolver.resolve("feiShu", null, "union"));
        assertThrows(CommonException.class, () -> resolver.resolve("feiShu", "open", "union"));
        assertThrows(CommonException.class, () -> resolver.resolve("feiShu", null, null));
    }
}
