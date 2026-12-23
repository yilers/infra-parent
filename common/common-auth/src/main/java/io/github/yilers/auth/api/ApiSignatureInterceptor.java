package io.github.yilers.auth.api;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Component;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.HandlerInterceptor;

import java.io.IOException;
import java.time.Duration;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * 机器接口认证。先验签再以Redis SET NX原子占用nonce，避免多节点并发重放。
 * Redis或凭证提供者不可用时拒绝调用，不降级放行；与可淘汰的跳转缓存区别对待。
 */
@Component
@Slf4j
public class ApiSignatureInterceptor implements HandlerInterceptor {
    private static final String NONCE_PREFIX = "infra:api:nonce:";
    private static final String RATE_PREFIX = "infra:api:rate:";
    private static final DefaultRedisScript<Long> RATE_SCRIPT = new DefaultRedisScript<>(
            "local n=redis.call('INCR',KEYS[1]); if n==1 then redis.call('EXPIRE',KEYS[1],60) end; return n",
            Long.class);
    private final ObjectProvider<ApiCredentialProvider> credentials;
    private final ObjectProvider<StringRedisTemplate> redis;

    public ApiSignatureInterceptor(ObjectProvider<ApiCredentialProvider> credentials,
                                   ObjectProvider<StringRedisTemplate> redis) {
        this.credentials = credentials;
        this.redis = redis;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler)
            throws Exception {
        if (!request.getServletPath().startsWith(ApiSignProtocol.PREFIX)) {
            return true;
        }
        // 路径本身不代表放行：未声明能力的机器接口一律拒绝。
        if (!(handler instanceof HandlerMethod method)
                || method.getMethodAnnotation(ApiPermission.class) == null) {
            response.sendError(HttpServletResponse.SC_FORBIDDEN, ApiAuthMessages.resolve(ApiAuthMessages.Code.PERMISSION_UNDECLARED, request));
            return false;
        }
        ApiPermission permission = method.getMethodAnnotation(ApiPermission.class);
        if (!"POST".equals(request.getMethod()) || request.getQueryString() != null
                || request.getContentType() == null
                || !request.getContentType().toLowerCase(Locale.ROOT).startsWith(permission.multipart() ? "multipart/form-data" : "application/json")) {
            response.sendError(HttpServletResponse.SC_BAD_REQUEST, ApiAuthMessages.resolve(ApiAuthMessages.Code.REQUEST_INVALID, request));
            return false;
        }
        String key = validHeader(request, ApiSignProtocol.ACCESS_KEY, "[A-Za-z0-9_-]{16,64}");
        String timestamp = validHeader(request, ApiSignProtocol.TIMESTAMP, "[0-9]{13}");
        String nonce = validHeader(request, ApiSignProtocol.NONCE, "[A-Za-z0-9_-]{16,64}");
        String signature = validHeader(request, ApiSignProtocol.SIGNATURE, "[0-9a-f]{64}");
        if (key == null || timestamp == null || nonce == null || signature == null) {
            return rejectAuthentication(request, response);
        }
        String stage = "读取签名正文";
        try {
            byte[] body = (byte[]) request.getAttribute(ApiBodyFilter.BODY_ATTRIBUTE);
            if (!permission.multipart() && body == null) {
                throw new IllegalStateException("签名正文过滤器未提供正文");
            }
            stage = "读取调用凭证";
            ApiCredentialIdentity identity = credentials.getObject().findByAccessKey(key);
            if (identity == null || identity.tenantId() == null || identity.credentialId() == null) {
                return rejectAuthentication(request, response);
            }
            stage = "校验签名";
            var template = ApiSignProtocol.template(identity.secret());
            if (!template.isValidTimestamp(Long.parseLong(timestamp))) {
                return rejectAuthentication(request, response);
            }
            Map<String, String> values;
            if (permission.multipart()) {
                var meta = request.getPart("meta");
                var file = request.getPart("file");
                if (meta == null || file == null || request.getParts().size() != 2
                        || meta.getSize() > ApiSignProtocol.MAX_BODY_BYTES) {
                    return rejectAuthentication(request, response);
                }
                try (var data = meta.getInputStream(); var content = file.getInputStream()) {
                    values = ApiSignProtocol.multipartParameters(key, request.getRequestURI(), timestamp,
                            nonce, data.readAllBytes(), content);
                }
            } else {
                values = ApiSignProtocol.parameters(key, request.getMethod(),
                        request.getRequestURI(), timestamp, nonce, body);
            }
            String expected = template.createSign(values);
            if (!java.security.MessageDigest.isEqual(
                    expected.getBytes(java.nio.charset.StandardCharsets.US_ASCII),
                    signature.getBytes(java.nio.charset.StandardCharsets.US_ASCII))) {
                return rejectAuthentication(request, response);
            }
            if (!identity.permissions().contains(permission.code())) {
                response.sendError(HttpServletResponse.SC_FORBIDDEN, ApiAuthMessages.resolve(ApiAuthMessages.Code.PERMISSION_DENIED, request));
                return false;
            }
            stage = "登记请求 nonce";
            StringRedisTemplate storage = redis.getObject();
            Boolean accepted = storage.opsForValue().setIfAbsent(
                    NONCE_PREFIX + identity.credentialId() + ":" + nonce, "1",
                    Duration.ofMillis(ApiSignProtocol.WINDOW_MILLIS * 2 + 1000));
            if (!Boolean.TRUE.equals(accepted)) {
                return rejectAuthentication(request, response);
            }
            stage = "更新请求限流计数";
            Long count = storage.execute(RATE_SCRIPT, List.of(RATE_PREFIX + identity.credentialId()));
            if (count == null || count > identity.requestsPerMinute()) {
                response.sendError(429, ApiAuthMessages.resolve(ApiAuthMessages.Code.RATE_LIMITED, request));
                return false;
            }
            ApiCallerContext.set(new ApiCallerContext.Caller(identity.credentialId(), identity.tenantId()));
            return true;
        } catch (RuntimeException e) {
            // 仅记录内部故障的阶段和类型，避免签名参数及凭证出现在日志中。
            log.warn("机器接口认证异常 stage={} permission={} errorType={}",
                    stage, permission.code(), e.getClass().getName());
            return rejectAuthentication(request, response);
        }
    }

    private static boolean rejectAuthentication(HttpServletRequest request, HttpServletResponse response)
            throws IOException {
        response.sendError(HttpServletResponse.SC_UNAUTHORIZED,
                ApiAuthMessages.resolve(ApiAuthMessages.Code.AUTH_FAILED, request));
        return false;
    }

    private static String validHeader(HttpServletRequest request, String header, String pattern) {
        String value = request.getHeader(header);
        return value != null && value.matches(pattern) ? value : null;
    }
}
