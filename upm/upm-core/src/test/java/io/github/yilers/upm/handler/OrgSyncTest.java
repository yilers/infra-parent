package io.github.yilers.upm.handler;

import io.github.yilers.upm.entity.ThirdAuthConfig;
import io.github.yilers.upm.orgsync.DingTalkOrgSyncProvider;
import io.github.yilers.upm.orgsync.OrgAccounts;
import io.github.yilers.upm.orgsync.OrgSyncProvider.Department;
import io.github.yilers.upm.orgsync.OrgSyncProvider.Member;
import io.github.yilers.upm.request.OrgSyncRequest.Rule;
import io.github.yilers.web.exception.CommonException;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class OrgSyncTest {
    private final Member member = new Member("u", null, "union", "张三", "13800000000",
            "work@example.com", "", List.of("2", "3"));

    @Test
    void accountRulesProtectMobileAndSuffixDomainDuplicates() {
        assertEquals("zhangsan2@demo.cn", OrgAccounts.generate(member, Rule.PINYIN, "demo.cn", "zhangsan@demo.cn"::equals));
        assertEquals("work@demo.cn", OrgAccounts.generate(member, Rule.EMAIL_PREFIX, "demo.cn", value -> false));
        assertEquals("13800000000@demo.cn", OrgAccounts.generate(member, Rule.PHONE_DOMAIN, "demo.cn", value -> false));
        assertEquals("13800000000", OrgAccounts.generate(member, Rule.PHONE, "demo.cn", value -> false));
        assertNull(OrgAccounts.generate(member, Rule.PHONE, "demo.cn", value -> true));
    }

    @Test
    void selectionExpandsDescendantsAndRejectsUnknownDepartment() {
        var all = List.of(new Department("1",null,"公司"),new Department("2","1","开发"),
                new Department("3","1","销售"),new Department("4","2","后端"));
        assertEquals(List.of(all.get(1),all.get(3)),OrgSyncHandler.select(all,List.of("2")));
        assertThrows(CommonException.class,()->OrgSyncHandler.select(all,List.of("5")));
    }

    @Test
    void readsNumericDepartmentsAndCombinesMembershipAcrossPages() {
        var builder = RestClient.builder();
        var server = MockRestServiceServer.bindTo(builder).build();
        var provider = new DingTalkOrgSyncProvider(builder.build());
        var config = new ThirdAuthConfig();
        config.setClientId("app");
        config.setClientSecret("secret");
        String token = "https://api.dingtalk.com/v1.0/oauth2/accessToken";
        String prefix = "https://oapi.dingtalk.com/topapi/v2/";
        String suffix = "?access_token=test";
        expect(server,token,"{\"accessToken\":\"test\"}");
        expect(server,prefix+"department/get"+suffix,"{\"errcode\":0,\"result\":{\"name\":\"root\"}}");
        expect(server,prefix+"department/listsub"+suffix,"{\"errcode\":0,\"result\":[{\"name\":\"dev\",\"dept_id\":2}]}");
        expect(server,prefix+"department/listsub"+suffix,"{\"errcode\":0,\"result\":[]}");
        expect(server,token,"{\"accessToken\":\"test\"}");
        String path = prefix+"user/list"+suffix;
        expect(server,path,"{\"errcode\":0,\"result\":{\"list\":[],\"has_more\":true,\"next_cursor\":100}}");
        String page = """
                {"errcode":0,"result":{"list":[{"userid":"u","unionid":"union","name":"张三"}],"has_more":false}}
                """;
        expect(server,path,page);
        expect(server,path,page);
        var members = provider.members(config,provider.departments(config));
        assertEquals(1,members.size());
        assertEquals(List.of("1","2"),members.getFirst().departments());
        server.verify();
    }

    private void expect(MockRestServiceServer server,String url,String response) {
        server.expect(requestTo(url)).andRespond(withSuccess(response,MediaType.APPLICATION_JSON));
    }
}
