package io.github.yilers.upm.request;

import io.github.yilers.upm.enums.MfaPolicy;
import jakarta.validation.Validation;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 校验登录策略保存请求，防止密码失败次数的数值约束误用于策略枚举。 */
class TenantLoginPolicyRequestTest {

    @Test
    void validatePolicyAndFailureLimitsIndependently() {
        TenantLoginPolicyRequest request = new TenantLoginPolicyRequest();
        request.setFailureWindowMinutes(10);
        request.setLockDurationMinutes(10);
        try (var factory = Validation.buildDefaultValidatorFactory()) {
            var validator = factory.getValidator();
            for (MfaPolicy policy : MfaPolicy.values()) {
                request.setMfaPolicy(policy);
                for (int limit : new int[]{1, 20}) {
                    request.setMaxFailures(limit);
                    assertTrue(validator.validate(request).isEmpty());
                }
            }

            for (Integer limit : new Integer[]{null, 0, 21}) {
                request.setMaxFailures(limit);
                var violations = validator.validate(request);
                assertEquals(1, violations.size());
                assertEquals("maxFailures", violations.iterator().next().getPropertyPath().toString());
            }

            request.setMaxFailures(3);
            request.setMfaPolicy(null);
            var violations = validator.validate(request);
            assertEquals(1, violations.size());
            assertEquals("mfaPolicy", violations.iterator().next().getPropertyPath().toString());
        }
    }
}
