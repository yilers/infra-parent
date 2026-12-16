package io.github.yilers.upm.mfa;

import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.upm.entity.TenantLoginPolicy;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.web.exception.CommonException;
import lombok.RequiredArgsConstructor;
import org.redisson.api.RAtomicLong;
import org.redisson.api.RBucket;
import org.redisson.api.RLock;
import org.redisson.api.RedissonClient;
import org.redisson.client.codec.StringCodec;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;

import java.time.Duration;
import java.util.function.Supplier;

/** 只保存短期认证状态，按租户和用户串行校验，换一个 challenge 也不能绕过失败限制。 */
@Component
@RequiredArgsConstructor
public class MfaChallenges {
    private static final Duration LIFETIME = Duration.ofMinutes(5);
    private static final JsonMapper JSON = JsonMapper.builder().build();
    private final RedissonClient redis;

    /** 个人设置绑定到当前会话，登录挑战绑定到已校验的账号和终端，两种用途不能互换。 */
    public record Challenge(Long tenantId, Long userId, Integer userVersion, String device,
                            String sessionHash, Long bindingId, Integer bindingVersion, String encryptedSeed) {
    }

    public String create(Challenge challenge) {
        String id = MfaCodes.challengeId();
        bucket(id).set(JSON.writeValueAsString(challenge), LIFETIME);
        return id;
    }

    public Challenge read(String id) {
        String value = bucket(id).get();
        if (value == null) {
            throw new CommonException(UpmMessage.MFA_EXPIRED);
        }
        return JSON.readValue(value, Challenge.class);
    }

    /** 在发放令牌或写入新绑定前原子消费，避免并发通过和过期边界重放。 */
    public void consume(String id, Challenge expected) {
        String value = bucket(id).getAndDelete();
        if (value == null || !expected.equals(JSON.readValue(value, Challenge.class))) {
            throw new CommonException(UpmMessage.MFA_EXPIRED);
        }
    }

    private RBucket<String> bucket(String id) {
        if (id == null || !id.matches("[0-9a-f]{64}")) {
            throw new CommonException(UpmMessage.MFA_EXPIRED);
        }
        return redis.getBucket(CommonConst.MFA_CACHE_PREFIX + "challenge:" + MfaCodes.digest(id), StringCodec.INSTANCE);
    }

    public <T> T locked(Long tenantId, Long userId, Supplier<T> work) {
        RLock lock = redis.getLock(CommonConst.MFA_CACHE_PREFIX + "lock:" + tenantId + ":" + userId);
        if (!lock.tryLock()) {
            throw new CommonException(UpmMessage.MFA_CHANGED);
        }
        try {
            return work.get();
        } finally {
            lock.unlock();
        }
    }

    private RAtomicLong failures(User user) {
        return redis.getAtomicLong(CommonConst.MFA_CACHE_PREFIX + "failures:" + user.getTenantId() + ":" + user.getId());
    }

    public void check(User user, TenantLoginPolicy policy) {
        if (failures(user).get() >= policy.getMfaMaxFailures()) {
            throw new CommonException(UpmMessage.MFA_LOCKED);
        }
    }

    public void fail(User user, TenantLoginPolicy policy) {
        RAtomicLong counter = failures(user);
        long count = counter.incrementAndGet();
        counter.expire(Duration.ofMinutes(policy.getMfaLockMinutes()));
        throw new CommonException(count >= policy.getMfaMaxFailures()
                ? UpmMessage.MFA_LOCKED : UpmMessage.MFA_INVALID);
    }

    public void clear(User user) {
        failures(user).delete();
    }
}
