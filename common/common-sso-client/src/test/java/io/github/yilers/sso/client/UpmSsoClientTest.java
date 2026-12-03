package io.github.yilers.sso.client;

import cn.dev33.satoken.SaManager;
import cn.dev33.satoken.context.SaHolder;
import cn.dev33.satoken.context.mock.SaRequestForMock;
import cn.dev33.satoken.context.mock.SaTokenContextMockUtil;
import cn.dev33.satoken.json.SaJsonTemplate;
import cn.dev33.satoken.sign.config.SaSignConfig;
import cn.dev33.satoken.sign.template.SaSignTemplate;
import cn.dev33.satoken.sso.config.SaSsoClientConfig;
import cn.dev33.satoken.sso.model.SaCheckTicketResult;
import cn.dev33.satoken.sso.processor.SaSsoClientProcessor;
import cn.dev33.satoken.sso.template.SaSsoClientTemplate;
import cn.dev33.satoken.stp.StpUtil;
import cn.dev33.satoken.util.SaResult;
import io.github.yilers.auth.AuthService;
import io.github.yilers.web.exception.CommonException;
import org.junit.jupiter.api.Test;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.test.context.runner.WebApplicationContextRunner;
import org.springframework.web.util.UriComponentsBuilder;
import org.springframework.web.util.UriUtils;
import tools.jackson.databind.json.JsonMapper;

import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class UpmSsoClientTest {
    private final WebApplicationContextRunner runner = new WebApplicationContextRunner()
            .withConfiguration(AutoConfigurations.of(UpmSsoClientAutoConfiguration.class));

    @Test
    void leavesClientInactiveWhenNoApplicationIsConfigured() {
        runner.run(context -> assertThat(context).doesNotHaveBean(UpmSsoClientService.class));
    }

    @Test
    void importsDefaultEndpointsAndPermissionsProviderWhenConfigured() {
        configured().run(context -> {
            assertThat(context).hasSingleBean(UpmSsoClientService.class)
                    .hasSingleBean(UpmSsoClientController.class).hasSingleBean(AuthService.class);
            var config = context.getBean(UpmSsoClientService.class).publicConfig();
            assertThat(config.client()).isEqualTo("yilers.com:oa");
            assertThat(config.toString()).doesNotContain("test-secret");
        });
    }

    @Test
    void allowsHostToProvideItsOwnEndpoints() {
        configured().withPropertyValues("upm.sso.client.web-enabled=false").run(context ->
                assertThat(context).hasSingleBean(UpmSsoClientService.class)
                        .doesNotHaveBean(UpmSsoClientController.class));
    }

    @Test
    void failsFastWhenConfiguredClientHasNoSecret() {
        configured().withPropertyValues("upm.sso.client.secret-key=").run(context ->
                assertThat(context).hasFailed().getFailure()
                        .hasRootCauseMessage("upm.sso.client.secret-key 不能为空"));
    }

    @Test
    void rejectsLoginContextForAnotherClientOrUser() {
        assertThatThrownBy(() -> service(ticket("yilers.com:other", "10")).login("ticket"))
                .isInstanceOf(CommonException.class);
        assertThatThrownBy(() -> service(ticket("yilers.com:oa", "11")).login("ticket"))
                .isInstanceOf(CommonException.class);
    }

    @Test
    void signsTheNativeTicketRequestAndReturnsOnlyTheLocalToken() {
        configured().run(context -> {
            var previousContext = SaManager.getSaTokenContext();
            var previousJson = SaManager.getSaJsonTemplate();
            var mapper = JsonMapper.builder().build();
            SaManager.setSaJsonTemplate(new SaJsonTemplate() {
                @Override
                public String objectToJson(Object value) {
                    return mapper.writeValueAsString(value);
                }

                @Override
                public <T> T jsonToObject(String text, Class<T> type) {
                    return mapper.readValue(text, type);
                }
            });
            SaTokenContextMockUtil.setMockContext();
            try {
                var nativeSigner = new SaSignTemplate(new SaSignConfig("test-secret"));
                context.getBean(SaSsoClientProcessor.class).ssoClientTemplate.strategy.sendRequest = url -> {
                    var uri = UriComponentsBuilder.fromUriString(url).build();
                    assertThat(uri.getPath()).isEqualTo("/sso/pushS");
                    var signed = new HashMap<String, String>();
                    uri.getQueryParams().forEach((name, values) ->
                            signed.put(name, UriUtils.decode(values.getFirst(), StandardCharsets.UTF_8)));
                    assertThat(signed).containsEntry("client", "yilers.com:oa").containsEntry("ticket", "test-ticket");
                    assertThat(nativeSigner.createSign(signed)).isEqualTo(signed.get(SaSignTemplate.sign));
                    return mapper.writeValueAsString(ticket("yilers.com:oa", "10").result
                            .set("loginId", "10").set("tokenValue", "upm-token").set("remainTokenTimeout", 90));
                };
                var service = context.getBean(UpmSsoClientService.class);
                assertThat(service.login("test-ticket").tokenValue()).isNotEqualTo("upm-token");
                assertThat(service.current().permissions()).containsExactly("oa:approval:list");
            } finally {
                if (StpUtil.isLogin()) StpUtil.logout();
                SaTokenContextMockUtil.clearContext();
                SaManager.setSaTokenContext(previousContext);
                SaManager.setSaJsonTemplate(previousJson);
            }
        });
    }

    @Test
    void issuesLocalTokenAndReadsAppPermissionsFromItsSession() {
        var previousContext = SaManager.getSaTokenContext();
        SaTokenContextMockUtil.setMockContext();
        var service = service(ticket("yilers.com:oa", "10"));
        try {
            var login = service.login("ticket");
            assertThat(login.tokenValue()).isNotBlank().isNotEqualTo("upm-token");
            assertThat(login.toString()).doesNotContain(login.tokenValue());
            assertThat(login.tokenTimeout()).isBetween(1L, 90L);
            assertThat(service.current().application().tenantId()).isEqualTo(1L);
            assertThat(service.current().dataScope()).isNull();
            var auth = new UpmSsoAuthServiceImpl(service);
            assertThat(auth.getPermissionList(10L, "login")).containsExactly("oa:approval:list");
            assertThat(auth.getPermissionList(11L, "login")).isEmpty();

            // 模拟 UPM 不可用，业务退出仍应销毁当前会话。
            service.logout();
            assertThat(StpUtil.isLogin()).isFalse();
        } finally {
            if (StpUtil.isLogin()) StpUtil.logout();
            SaTokenContextMockUtil.clearContext();
            SaManager.setSaTokenContext(previousContext);
        }
    }

    @Test
    void rejectsUnsignedLogoutAndAcceptsSignedUpmLogout() {
        var previousContext = SaManager.getSaTokenContext();
        SaTokenContextMockUtil.setMockContext();
        var service = service(ticket("yilers.com:oa", "10"));
        try {
            service.login("ticket");
            var request = (SaRequestForMock) SaHolder.getRequest();
            request.parameterMap.put("msgType", "logoutCall");
            request.parameterMap.put("loginId", "10");
            request.parameterMap.put("autoLogout", "false");
            assertThatThrownBy(service::receiveLogout).isInstanceOf(CommonException.class);
            assertThat(StpUtil.isLogin()).isTrue();

            var sign = new SaSignTemplate(new SaSignConfig("test-secret"));
            var params = sign.addSignParams(new HashMap<String, Object>(request.parameterMap));
            params.forEach((key, value) -> request.parameterMap.put(key, value.toString()));
            assertThat(((SaResult) service.receiveLogout()).getCode()).isEqualTo(200);
            assertThat(StpUtil.isLogin()).isFalse();
        } finally {
            if (StpUtil.isLogin()) StpUtil.logout();
            SaTokenContextMockUtil.clearContext();
            SaManager.setSaTokenContext(previousContext);
        }
    }

    private WebApplicationContextRunner configured() {
        return runner.withPropertyValues(
                "upm.sso.client.server-url=http://upm.test",
                "upm.sso.client.authorize-url=https://upm.test/#/sso/authorize",
                "upm.sso.client.client-id=yilers.com:oa",
                "upm.sso.client.secret-key=test-secret",
                "upm.sso.client.callback-url=https://oa.test/sso/callback");
    }

    private UpmSsoClientService service(SaCheckTicketResult result) {
        var properties = new UpmSsoClientProperties();
        properties.setClientId("yilers.com:oa");
        var processor = new SaSsoClientProcessor() {
            @Override
            public SaCheckTicketResult checkTicket(String ticket) {
                return result;
            }
        };
        var config = new SaSsoClientConfig().setClient("yilers.com:oa").setServerUrl("http://upm.test")
                .setPushUrl("/sso/pushS").setSecretKey("test-secret").setIsSlo(true).setIsCheckSign(true);
        var template = new SaSsoClientTemplate() {
            @Override
            public SaSsoClientConfig getClientConfig() {
                return config;
            }
        };
        template.strategy.sendRequest = url -> {
            throw new IllegalStateException("认证中心不可达");
        };
        processor.ssoClientTemplate = template;
        return new UpmSsoClientService(properties, processor, context -> {});
    }

    private SaCheckTicketResult ticket(String clientId, String loginId) {
        var result = new SaCheckTicketResult();
        result.loginId = loginId;
        result.remainTokenTimeout = 90L;
        result.tokenValue = "upm-token";
        result.result = SaResult.ok().set("upmContext", Map.of(
                "application", Map.of("clientId", clientId, "tenantId", "1"),
                "user", Map.of("id", "10", "name", "张三"),
                "permissions", List.of("oa:approval:list")));
        return result;
    }
}
