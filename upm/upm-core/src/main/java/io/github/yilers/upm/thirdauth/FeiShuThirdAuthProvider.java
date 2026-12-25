package io.github.yilers.upm.thirdauth;

import cn.hutool.v7.core.text.StrUtil;
import io.github.yilers.upm.entity.ThirdAuthConfig;
import io.github.yilers.upm.enums.ThirdAuthPlatformEnum;
import io.github.yilers.upm.i18n.UpmAccessMessage;
import io.github.yilers.web.exception.CommonException;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.util.UriComponentsBuilder;
import tools.jackson.databind.JsonNode;

import java.util.Map;

import static io.github.yilers.upm.config.ThirdAuthHttpConfig.THIRD_AUTH_REST_CLIENT;

/** 飞书企业自建应用网页授权。用户凭证只用于本次身份查询，不写入登录态或绑定表。 */
@Component
public class FeiShuThirdAuthProvider implements ThirdAuthProvider {

    private static final String AUTHORIZE = "https://accounts.feishu.cn/open-apis/authen/v1/authorize";
    private static final String TOKEN = "https://open.feishu.cn/open-apis/authen/v2/oauth/token";
    private static final String PROFILE = "https://open.feishu.cn/open-apis/authen/v1/user_info";
    private final RestClient restClient;

    public FeiShuThirdAuthProvider(@Qualifier(THIRD_AUTH_REST_CLIENT) RestClient restClient) {
        this.restClient = restClient;
    }

    @Override
    public String platform() {
        return ThirdAuthPlatformEnum.FEI_SHU.getCode();
    }

    @Override
    public String buildAuthorizeUrl(ThirdAuthConfig config, String state) {
        var builder = UriComponentsBuilder.fromUriString(AUTHORIZE)
                .queryParam("client_id", config.getClientId())
                .queryParam("response_type", "code")
                .queryParam("redirect_uri", "{callback}")
                .queryParam("state", state);
        // 飞书默认用户身份授权不需要附带钉钉的 openid 范围。
        if (StrUtil.isNotBlank(config.getScopes())) {
            builder.queryParam("scope", config.getScopes().replace(',', ' '));
        }
        return builder.encode().buildAndExpand(config.getRedirectUri()).toUriString();
    }

    @Override
    public ThirdAuthUserIdentity exchangeUserIdentity(ThirdAuthConfig config, String authCode) {
        try {
            JsonNode token = restClient.post().uri(TOKEN).contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("grant_type", "authorization_code", "client_id", config.getClientId(),
                            "client_secret", config.getClientSecret(), "code", authCode,
                            "redirect_uri", config.getRedirectUri()))
                    .retrieve().body(JsonNode.class);
            if (token == null || token.path("code").asInt(0) != 0 || StrUtil.isBlank(text(token, "access_token"))) {
                throw new CommonException(UpmAccessMessage.THIRD_FEISHU_AUTH_FAILED);
            }
            JsonNode response = restClient.get().uri(PROFILE)
                    .headers(headers -> headers.setBearerAuth(text(token, "access_token")))
                    .retrieve().body(JsonNode.class);
            if (response == null || response.path("code").asInt(-1) != 0) {
                throw new CommonException(UpmAccessMessage.THIRD_FEISHU_AUTH_FAILED);
            }
            JsonNode profile = response.path("data");
            String openId = text(profile, "open_id");
            if (StrUtil.isBlank(openId)) {
                throw new CommonException(UpmAccessMessage.THIRD_FEISHU_AUTH_FAILED);
            }
            // 已关联企业后，个人绑定和登录必须来自同一飞书企业。
            if (StrUtil.isNotBlank(config.getExternalOrgId())
                    && !config.getExternalOrgId().equals(text(profile, "tenant_key"))) {
                throw new CommonException(UpmAccessMessage.THIRD_FEISHU_ORG_MISMATCH);
            }
            return new ThirdAuthUserIdentity(openId, text(profile, "union_id"),
                    text(profile, "name"), text(profile, "avatar_url"));
        } catch (CommonException exception) {
            throw exception;
        } catch (RuntimeException exception) {
            // 第三方错误响应可能带授权码或令牌，不能转发给前端。
            throw new CommonException(UpmAccessMessage.THIRD_FEISHU_AUTH_FAILED);
        }
    }

    private String text(JsonNode source, String field) {
        String value = source.hasNonNull(field) ? source.get(field).asString() : null;
        return StrUtil.isBlank(value) ? null : value;
    }
}
