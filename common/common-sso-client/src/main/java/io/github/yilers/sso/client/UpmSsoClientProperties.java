package io.github.yilers.sso.client;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;

import java.net.URI;

@Getter
@Setter
@ConfigurationProperties("upm.sso.client")
public class UpmSsoClientProperties {
    /** 业务后端可以访问的 UPM 后端基地址。 */
    private URI serverUrl;

    /** 浏览器打开的 UPM 授权页地址，保留前端 Hash 路由。 */
    private URI authorizeUrl;

    /** UPM 中的完整客户端标识，格式为租户编码:应用编码。 */
    private String clientId;

    /** UPM 为此应用签发的客户端密钥，仅在服务端使用。 */
    private String secretKey;

    /** 浏览器回到业务前端的地址，需与 UPM 授权回调白名单一致。 */
    private URI callbackUrl;

    void validate() {
        requireHttpUrl(serverUrl, "server-url");
        requireHttpUrl(authorizeUrl, "authorize-url");
        requireHttpUrl(callbackUrl, "callback-url");
        if (serverUrl.getRawQuery() != null || serverUrl.getRawFragment() != null) {
            throw new IllegalArgumentException("upm.sso.client.server-url 不能包含查询参数或片段");
        }
        if (clientId == null || !clientId.matches("[^:\\s]+:[^:\\s]+")) {
            throw new IllegalArgumentException("upm.sso.client.client-id 必须填写完整的租户和应用编码");
        }
        if (secretKey == null || secretKey.isBlank()) {
            throw new IllegalArgumentException("upm.sso.client.secret-key 不能为空");
        }
    }

    private static void requireHttpUrl(URI uri, String field) {
        if (uri == null || uri.getHost() == null || uri.getRawUserInfo() != null
                || !("http".equalsIgnoreCase(uri.getScheme()) || "https".equalsIgnoreCase(uri.getScheme()))) {
            throw new IllegalArgumentException("upm.sso.client." + field + " 必须为 HTTP 或 HTTPS 地址");
        }
    }
}
