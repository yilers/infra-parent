package io.github.yilers.upm.handler;

import cn.dev33.satoken.stp.StpUtil;
import cn.hutool.v7.core.codec.binary.Base32;
import cn.hutool.v7.crypto.digest.BCrypt;
import io.github.yilers.upm.request.MfaProofRequest;
import cn.hutool.v7.crypto.digest.otp.TOTP;
import io.github.yilers.upm.entity.*;
import io.github.yilers.upm.enums.LoginStatus;
import io.github.yilers.upm.enums.MfaPolicy;
import io.github.yilers.upm.mfa.MfaChallenges;
import io.github.yilers.upm.mfa.MfaCipher;
import io.github.yilers.upm.mfa.MfaCodes;
import io.github.yilers.upm.request.MfaVerifyRequest;
import io.github.yilers.upm.response.LoginResponse;
import io.github.yilers.upm.service.*;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.web.permission.row.RowPermissionService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.redisson.api.RAtomicLong;
import org.redisson.api.RBucket;
import org.redisson.api.RLock;
import org.redisson.api.RedissonClient;
import org.redisson.client.codec.StringCodec;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Locale;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class MfaHandlerTest {
    private final User user = new User();
    private final TenantLoginPolicy policy = new TenantLoginPolicy();
    private final UserMfaService bindings = mock(UserMfaService.class);
    private final TenantLoginPolicyService policies = mock(TenantLoginPolicyService.class);
    private final UserService users = mock(UserService.class);
    private final TenantService tenants = mock(TenantService.class);
    private final RedissonClient redis = mock(RedissonClient.class);
    private final MfaCipher cipher = new MfaCipher(Base64.getEncoder().encodeToString(MfaCodes.randomBytes(32)));
    private final SessionLogoutHandler sessions = mock(SessionLogoutHandler.class);
    private final MfaPolicyHandler strategy = new MfaPolicyHandler(cipher, bindings, sessions);
    private final MfaHandler handler = new MfaHandler(bindings, policies, users, tenants,
            mock(UserRoleService.class), mock(RowPermissionService.class), new MfaChallenges(redis),
            cipher, sessions, strategy);
    private final RAtomicLong failures = mock(RAtomicLong.class);
    private final AtomicReference<String> state = new AtomicReference<>();

    @BeforeEach
    @SuppressWarnings("unchecked")
    void setUp() {
        ReflectionTestUtils.setField(strategy, "platformPolicy", MfaPolicy.OPTIONAL);
        user.setId(7L);
        user.setTenantId(8L);
        user.setAccount("test@example.org");
        user.setUserType("admin");
        user.setUsable(1);
        user.setVersion(1);
        Tenant tenant = new Tenant();
        tenant.setName("测试企业");
        when(tenants.getById(8L)).thenReturn(tenant);
        when(users.getById(7L)).thenReturn(user);
        when(policies.findByTenantId(8L)).thenReturn(policy);
        RBucket<String> bucket = mock(RBucket.class);
        when(redis.<String>getBucket(anyString(), eq(StringCodec.INSTANCE))).thenReturn(bucket);
        doAnswer(call -> {
            state.set(call.getArgument(0));
            return null;
        }).when(bucket).set(anyString(), eq(Duration.ofMinutes(5)));
        when(bucket.get()).thenAnswer(call -> state.get());
        when(bucket.getAndDelete()).thenAnswer(call -> state.getAndSet(null));
        when(redis.getAtomicLong(anyString())).thenReturn(failures);
        RLock lock = mock(RLock.class);
        when(redis.getLock(anyString())).thenReturn(lock);
        when(lock.tryLock()).thenReturn(true);
    }

    @AfterEach
    void clear() {
        RequestContextHolder.clear();
    }

    private LoginResponse token(User verified, String device) {
        assertSame(user, verified);
        assertEquals("web", device);
        LoginResponse response = new LoginResponse();
        response.setLoginStatus(LoginStatus.SUCCESS);
        return response;
    }

    private LoginResponse start() {
        return handler.login(user, "web", policy, this::token);
    }

    private LoginResponse verifyLogin(String id, String code) {
        return handler.verifyLogin(new MfaVerifyRequest(id, code, null),
                current -> assertEquals(8L, RequestContextHolder.getTenantId()), this::token);
    }

    @Test
    void policyUsesAccountTypeAndStricterPlatformMinimum() {
        assertEquals(LoginStatus.SUCCESS, start().getLoginStatus());
        policy.setMfaPolicy(MfaPolicy.ADMIN_REQUIRED);
        assertEquals(LoginStatus.MFA_BIND_REQUIRED, start().getLoginStatus());
        user.setUserType("user");
        assertEquals(LoginStatus.SUCCESS, start().getLoginStatus());
        ReflectionTestUtils.setField(strategy, "platformPolicy", MfaPolicy.ALL_REQUIRED);
        assertEquals(LoginStatus.MFA_BIND_REQUIRED, start().getLoginStatus());
    }

    @Test
    void firstEnrollmentDoesNotIssueATokenBeforeProofAndCannotReplay() {
        policy.setMfaPolicy(MfaPolicy.ALL_REQUIRED);
        LoginResponse login = start();
        assertNull(login.getTokenValue());
        String secret = login.getEnrollment().secret();
        assertFalse(state.get().contains(secret));
        assertTrue(login.getEnrollment().uri().contains("test%40example.org"));
        verify(bindings, never()).bind(any(), any());
        String code = String.format(Locale.ROOT, "%06d", new TOTP(Base32.decode(secret)).generate(Instant.now()));
        RequestContextHolder.setTenantId(99L);
        LoginResponse success = verifyLogin(login.getChallengeId(), code);
        assertEquals(99L, RequestContextHolder.getTenantId());
        assertEquals(8, success.getRecoveryCodes().size());
        ArgumentCaptor<UserMfa> saved = ArgumentCaptor.forClass(UserMfa.class);
        verify(bindings).bind(saved.capture(), isNull());
        assertFalse(saved.getValue().getRecoveryCodes().contains(success.getRecoveryCodes().getFirst()));
        assertThrows(CommonException.class, () -> verifyLogin(login.getChallengeId(), code));
    }

    @Test
    void optionalAccountWithBindingNeedsProofAndSpendsEachRecoveryCodeOnce() {
        UserMfa binding = new UserMfa();
        binding.setId(77L);
        binding.setVersion(1);
        String code = MfaCodes.recoveryCodes().getFirst();
        binding.setRecoveryCodes(MfaCodes.recoveryHash(code));
        when(bindings.find(7L)).thenReturn(binding);
        LoginResponse login = start();
        assertEquals(LoginStatus.MFA_REQUIRED, login.getLoginStatus());
        assertNull(login.getEnrollment());
        assertEquals(LoginStatus.SUCCESS, verifyLogin(login.getChallengeId(), code).getLoginStatus());
        assertEquals("", binding.getRecoveryCodes());
        String next = start().getChallengeId();
        assertThrows(CommonException.class, () -> verifyLogin(next, code));
        verify(failures).incrementAndGet();
        when(failures.get()).thenReturn(5L);
        assertThrows(CommonException.class, this::start);
    }

    @Test
    void personalEnrollmentRequiresOriginalSessionAndCannotIssueLoginToken() {
        RequestContextHolder.setTenantId(8L);
        String password = "a".repeat(32);
        user.setPassword(BCrypt.hashpw(password));
        try (var login = mockStatic(StpUtil.class)) {
            login.when(StpUtil::getLoginIdAsLong).thenReturn(7L);
            login.when(StpUtil::getTokenValue).thenReturn("current");
            var enrollment = handler.prepare(new MfaProofRequest(password, null));
            String id = enrollment.challengeId();
            String code = String.format(Locale.ROOT, "%06d",
                    new TOTP(Base32.decode(enrollment.secret())).generate(Instant.now()));
            assertThrows(CommonException.class, () -> verifyLogin(id, code));
            login.when(StpUtil::getTokenValue).thenReturn("different");
            var request = new MfaVerifyRequest(id, code, null);
            assertThrows(CommonException.class, () -> handler.bind(request));
            login.when(StpUtil::getTokenValue).thenReturn("current");
            assertEquals(8, handler.bind(request).size());
            verify(sessions).logout(7L);
            assertThrows(CommonException.class, () -> handler.bind(request));
        }
    }

    @Test
    void mandatoryEnrollmentRequiresChangingAnInitialPassword() {
        user.setExpand(UserExpandHelper.setInitPwd(null, true));
        policy.setMfaPolicy(MfaPolicy.ALL_REQUIRED);
        LoginResponse login = start();
        assertTrue(login.getEnrollment().changePassword());
        String code = String.format(Locale.ROOT, "%06d",
                new TOTP(Base32.decode(login.getEnrollment().secret())).generate(Instant.now()));
        assertThrows(CommonException.class, () -> verifyLogin(login.getChallengeId(), code));
        verify(bindings, never()).bind(any(), any());
    }

    @Test
    void resetDuringLoginInvalidatesPendingVerification() {
        UserMfa binding = new UserMfa();
        binding.setId(88L);
        when(bindings.find(7L)).thenReturn(binding).thenReturn(null);
        String id = start().getChallengeId();
        assertThrows(CommonException.class, () -> verifyLogin(id, "123456"));
        verify(bindings, never()).update(any());
    }
}
