package io.github.yilers.sso.client;

import cn.dev33.satoken.sso.config.SaSsoClientConfig;
import cn.dev33.satoken.sso.processor.SaSsoClientProcessor;
import cn.dev33.satoken.sso.template.SaSsoClientTemplate;
import cn.dev33.satoken.sign.template.SaSignTemplate;
import io.github.yilers.auth.AuthService;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.AutoConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

import java.net.http.HttpClient;
import java.time.Duration;
import java.util.Map;
import java.util.TreeMap;

/** 只有配置了客户端标识的 Servlet 业务服务才启用客户端。 */
@AutoConfiguration
@ConditionalOnWebApplication(type = ConditionalOnWebApplication.Type.SERVLET)
@ConditionalOnProperty(prefix = "upm.sso.client", name = "client-id")
@EnableConfigurationProperties(UpmSsoClientProperties.class)
public class UpmSsoClientAutoConfiguration {
    @Bean
    SaSsoClientProcessor upmSsoClientProcessor(UpmSsoClientProperties properties) {
        properties.validate();
        String serverUrl = properties.getServerUrl().toString().replaceFirst("/+$", "");
        SaSsoClientConfig config = new SaSsoClientConfig()
                .setClient(properties.getClientId())
                .setServerUrl(serverUrl)
                .setPushUrl("/sso/pushS")
                .setSecretKey(properties.getSecretKey())
                .setIsHttp(true)
                .setIsSlo(true)
                .setRegLogoutCall(false)
                .setIsCheckSign(true);
        config.setMode("ticket");

        // 配置作用在当前客户端实例，避免改动 Sa-Token 的全局 SSO 配置。
        var template = new SaSsoClientTemplate() {
            @Override
            public SaSsoClientConfig getClientConfig() {
                return config;
            }

            @Override
            public SaSignTemplate getSignTemplate() {
                // 沿用原生签名格式和摘要算法，避免默认 debug 日志打印密钥与 ticket。
                return new SaSignTemplate(super.getSignTemplate().getSignConfig()) {
                    @Override
                    public String createSign(Map<String, ?> parameters) {
                        var sorted = new TreeMap<>(parameters);
                        sorted.remove(SaSignTemplate.sign);
                        return digestFullStr(joinParamsDictSort(sorted) + "&" + SaSignTemplate.key + "=" + getSecretKey());
                    }
                };
            }
        };
        var requestFactory = new JdkClientHttpRequestFactory(HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(3)).build());
        requestFactory.setReadTimeout(Duration.ofSeconds(5));
        RestClient http = RestClient.builder().requestFactory(requestFactory).build();
        template.strategy.sendRequest = url -> http.get().uri(java.net.URI.create(url)).retrieve().body(String.class);

        var processor = new SaSsoClientProcessor();
        processor.ssoClientTemplate = template;
        return processor;
    }

    @Bean
    UpmSsoClientService upmSsoClientService(UpmSsoClientProperties properties,
                                           @Qualifier("upmSsoClientProcessor") SaSsoClientProcessor processor,
                                           ObjectProvider<UpmSsoLoginPolicy> loginPolicy) {
        return new UpmSsoClientService(properties, processor, loginPolicy.getIfAvailable(() -> context -> {}));
    }

    @Bean
    @ConditionalOnMissingBean
    @ConditionalOnProperty(prefix = "upm.sso.client", name = "web-enabled", matchIfMissing = true)
    UpmSsoClientController upmSsoClientController(UpmSsoClientService service) {
        return new UpmSsoClientController(service);
    }

    @Bean
    @ConditionalOnMissingBean(AuthService.class)
    AuthService upmSsoAuthService(UpmSsoClientService service) {
        return new UpmSsoAuthServiceImpl(service);
    }
}
