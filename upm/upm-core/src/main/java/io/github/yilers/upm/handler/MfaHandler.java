package io.github.yilers.upm.handler;

import cn.dev33.satoken.stp.StpUtil;
import cn.hutool.v7.crypto.digest.BCrypt;
import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.upm.entity.TenantLoginPolicy;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.entity.UserMfa;
import io.github.yilers.upm.enums.LoginStatus;
import io.github.yilers.upm.enums.MfaPolicy;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.upm.mfa.MfaChallenges;
import io.github.yilers.upm.mfa.MfaChallenges.Challenge;
import io.github.yilers.upm.mfa.MfaCipher;
import io.github.yilers.upm.mfa.MfaCodes;
import io.github.yilers.upm.request.MfaProofRequest;
import io.github.yilers.upm.request.MfaVerifyRequest;
import io.github.yilers.upm.response.LoginResponse;
import io.github.yilers.upm.response.MfaEnrollment;
import io.github.yilers.upm.response.MfaStatus;
import io.github.yilers.upm.service.TenantLoginPolicyService;
import io.github.yilers.upm.service.TenantService;
import io.github.yilers.upm.service.UserMfaService;
import io.github.yilers.upm.service.UserRoleService;
import io.github.yilers.upm.service.UserService;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.web.permission.row.RowPermissionService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.function.BiFunction;
import java.util.function.Consumer;
import java.util.stream.Collectors;

/** 统一处理登录挑战与个人验证器管理。认证状态以当前租户中的绑定记录为准。 */
@Component
@RequiredArgsConstructor
public class MfaHandler {
    /** 与现有登录接口的密码摘要格式保持一致。 */
    private static final String PASSWORD_DIGEST = "[a-fA-F0-9]{32}";
    private final UserMfaService bindings;
    private final TenantLoginPolicyService policies;
    private final UserService userService;
    private final TenantService tenantService;
    private final UserRoleService userRoleService;
    private final RowPermissionService rowPermissionService;
    private final MfaChallenges challenges;
    private final MfaCipher cipher;
    private final SessionLogoutHandler sessions;
    private final MfaPolicyHandler mfaPolicyHandler;

    /** 已绑定账号始终验证，策略只决定未绑定账号能否直接登录。 */
    public LoginResponse login(User user, String device, TenantLoginPolicy policy,
                               BiFunction<User, String, LoginResponse> issueToken) {
        return challenges.locked(user.getTenantId(), user.getId(), () -> {
            UserMfa binding = bindings.find(user.getId());
            if (binding == null && !required(user, policy)) {
                return issueToken.apply(user, device);
            }
            challenges.check(user, defaults(policy));
            LoginResponse result = new LoginResponse();
            result.setIsLogin(false);
            if (binding == null) {
                MfaEnrollment enrollment = enroll(user, device, null, null);
                result.setLoginStatus(LoginStatus.MFA_BIND_REQUIRED);
                result.setEnrollment(enrollment);
                result.setChallengeId(enrollment.challengeId());
            } else {
                result.setLoginStatus(LoginStatus.MFA_REQUIRED);
                result.setChallengeId(challenges.create(new Challenge(user.getTenantId(), user.getId(),
                        user.getVersion(), device, null, binding.getId(), binding.getVersion(), null)));
            }
            return result;
        });
    }

    /** 登录验证只接受匿名登录流程签发的凭证，账号和终端均从 Redis 恢复。 */
    public LoginResponse verifyLogin(MfaVerifyRequest request, Consumer<User> checkAccess,
                                     BiFunction<User, String, LoginResponse> issueToken) {
        Challenge challenge = challenges.read(request.challengeId());
        if (challenge.sessionHash() != null) {
            throw new CommonException(UpmMessage.MFA_EXPIRED);
        }
        Long previous = RequestContextHolder.getTenantId();
        try {
            RequestContextHolder.setTenantId(challenge.tenantId());
            return challenges.locked(challenge.tenantId(), challenge.userId(), () -> {
                User user = load(challenge.userId());
                checkAccess.accept(user);
                List<String> codes = finish(user, request, challenge);
                LoginResponse result = issueToken.apply(user, challenge.device());
                result.setRecoveryCodes(codes);
                return result;
            });
        } finally {
            RequestContextHolder.setTenantId(previous);
        }
    }

    public MfaStatus status() {
        User user = load(StpUtil.getLoginIdAsLong());
        UserMfa binding = bindings.find(user.getId());
        return new MfaStatus(binding != null, required(user, policy(user)),
                binding == null ? null : binding.getBindTime(), binding == null ? 0 : hashes(binding).size());
    }

    /** 换绑必须先证明拥有旧验证器或恢复码，取消扫码不会替换旧密钥。 */
    public MfaEnrollment prepare(MfaProofRequest proof) {
        return withProof(proof, (user, binding) -> enroll(user, null, sessionHash(), binding));
    }

    public List<String> bind(MfaVerifyRequest request) {
        Challenge challenge = challenges.read(request.challengeId());
        if (!sessionHash().equals(challenge.sessionHash()) || challenge.encryptedSeed() == null
                || !challenge.userId().equals(StpUtil.getLoginIdAsLong())
                || !challenge.tenantId().equals(RequestContextHolder.getTenantId())) {
            throw new CommonException(UpmMessage.MFA_EXPIRED);
        }
        return challenges.locked(challenge.tenantId(), challenge.userId(),
                () -> finish(load(challenge.userId()), request, challenge));
    }

    public List<String> regenerate(MfaProofRequest proof) {
        return withProof(proof, (user, binding) -> {
            requireBound(binding);
            List<String> codes = replaceCodes(binding);
            bindings.update(binding);
            return codes;
        });
    }

    public void unbind(MfaProofRequest proof) {
        withProof(proof, (user, binding) -> {
            if (required(user, policy(user))) {
                throw new CommonException(UpmMessage.MFA_REQUIRED);
            }
            remove(user, binding);
            return null;
        });
    }

    /** 管理员先复核自身身份。重置不得跨租户、超出行权限或用于绕过本人强制策略。 */
    public void reset(Long userId, MfaProofRequest proof) {
        withProof(proof, (operator, ownBinding) -> {
            if (userId.equals(operator.getId())) {
                throw new CommonException(UpmMessage.USER_CANNOT_OPERATE_SELF);
            }
            return challenges.locked(operator.getTenantId(), userId, () -> {
                User target = load(userId);
                rowPermissionService.checkPermission(operator.getId(), target.getDeptId(), target.getCreateId());
                boolean platformAdmin = StpUtil.hasRole(CommonConst.PLATFORM_ADMIN_ROLE_CODE);
                if (!platformAdmin && (!CommonConst.YES.equals(target.getOperable())
                        || userRoleService.findRoleListByUserId(userId).stream().anyMatch(role ->
                        CommonConst.PLATFORM_ADMIN_ROLE_CODE.equals(role.getRoleCode())
                                || CommonConst.TENANT_ADMIN_ROLE_CODE.equals(role.getRoleCode())))) {
                    throw new CommonException(UpmMessage.MFA_FORBIDDEN);
                }
                remove(target, bindings.find(userId));
                return null;
            });
        });
    }

    private void remove(User user, UserMfa binding) {
        requireBound(binding);
        bindings.remove(binding);
        challenges.clear(user);
        sessions.logout(user.getId());
    }

    private void requireBound(UserMfa binding) {
        if (binding == null) {
            throw new CommonException(UpmMessage.MFA_CHANGED);
        }
    }

    private String sessionHash() {
        return MfaCodes.digest(StpUtil.getTokenValue());
    }

    private User load(Long id) {
        User user = userService.getById(id);
        if (user == null || !CommonConst.YES.equals(user.getUsable())
                || !Objects.equals(user.getTenantId(), RequestContextHolder.getTenantId())) {
            throw new CommonException(UpmMessage.LOGIN_ACCOUNT_DISABLED);
        }
        return user;
    }

    private TenantLoginPolicy policy(User user) {
        return defaults(policies.findByTenantId(user.getTenantId()));
    }

    private TenantLoginPolicy defaults(TenantLoginPolicy policy) {
        return policy == null ? new TenantLoginPolicy() : policy;
    }

    private boolean required(User user, TenantLoginPolicy policy) {
        return mfaPolicyHandler.effective(policy == null ? MfaPolicy.OPTIONAL : policy.getMfaPolicy())
                .requires(user.getUserType());
    }

    private MfaEnrollment enroll(User user, String device, String session, UserMfa binding) {
        String secret = MfaCodes.seed();
        String id = challenges.create(new Challenge(user.getTenantId(), user.getId(), user.getVersion(),
                device, session, binding == null ? null : binding.getId(),
                binding == null ? null : binding.getVersion(), cipher.encrypt(user, secret)));
        String issuer = encode(tenantService.getById(user.getTenantId()).getName().replace(':', '-'));
        String account = encode(user.getAccount().replace(':', '-'));
        String uri = "otpauth://totp/" + issuer + ":" + account + "?secret=" + secret + "&issuer=" + issuer;
        return new MfaEnrollment(id, secret, uri, UserExpandHelper.isInitPwd(user.getExpand()));
    }

    private String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8).replace("+", "%20");
    }

    /** 校验密码和已有验证器。即使使用恢复码换绑，也先落库消费旧码。 */
    private <T> T withProof(MfaProofRequest proof, BiFunction<User, UserMfa, T> work) {
        Long id = StpUtil.getLoginIdAsLong();
        return challenges.locked(RequestContextHolder.getTenantId(), id, () -> {
            User user = load(id);
            TenantLoginPolicy policy = policy(user);
            challenges.check(user, policy);
            if (proof.password() == null || !proof.password().matches(PASSWORD_DIGEST)
                    || !BCrypt.checkpw(proof.password(), user.getPassword())) {
                challenges.fail(user, policy);
            }
            UserMfa binding = bindings.find(id);
            if (binding != null) {
                verifyExisting(user, binding, proof.code(), policy);
                bindings.update(binding);
                challenges.clear(user);
            }
            return work.apply(user, binding);
        });
    }

    /** 重新核对版本，密码变更、换绑、重置及其他登录成功均使旧挑战失效。 */
    private List<String> finish(User user, MfaVerifyRequest request, Challenge challenge) {
        UserMfa binding = bindings.find(user.getId());
        if (!Objects.equals(challenge.userVersion(), user.getVersion())
                || !Objects.equals(challenge.bindingId(), binding == null ? null : binding.getId())
                || !Objects.equals(challenge.bindingVersion(), binding == null ? null : binding.getVersion())) {
            throw new CommonException(UpmMessage.MFA_EXPIRED);
        }
        TenantLoginPolicy policy = policy(user);
        challenges.check(user, policy);
        if (challenge.encryptedSeed() == null) {
            requireBound(binding);
            verifyExisting(user, binding, request.code(), policy);
            challenges.consume(request.challengeId(), challenge);
            bindings.update(binding);
            challenges.clear(user);
            return null;
        }

        long step = verifyCode(user, challenge.encryptedSeed(), request.code(), -1, policy);
        User passwordChange = initialPasswordChange(user, request.newPassword());
        challenges.consume(request.challengeId(), challenge);
        UserMfa next = binding == null ? new UserMfa() : binding;
        next.setTenantId(user.getTenantId());
        next.setUserId(user.getId());
        next.setMfaType("TOTP");
        next.setBindTime(LocalDateTime.now());
        next.setLastVerifyTime(next.getBindTime());
        next.setSecretCipher(challenge.encryptedSeed());
        next.setLastUsedStep(step);
        List<String> codes = replaceCodes(next);
        bindings.bind(next, passwordChange);
        challenges.clear(user);
        sessions.logout(user.getId());
        return codes;
    }

    private User initialPasswordChange(User user, String password) {
        if (!UserExpandHelper.isInitPwd(user.getExpand())) {
            return null;
        }
        if (password == null || !password.matches(PASSWORD_DIGEST) || BCrypt.checkpw(password, user.getPassword())) {
            throw new CommonException(UpmMessage.MFA_PASSWORD);
        }
        User change = new User();
        change.setId(user.getId());
        change.setVersion(user.getVersion());
        change.setExpand(UserExpandHelper.setInitPwd(user.getExpand(), false));
        change.setPassword(BCrypt.hashpw(password));
        return change;
    }

    /** 动态码只接受六位数字，恢复码只比较摘要，成功后删除对应摘要。 */
    private void verifyExisting(User user, UserMfa binding, String code, TenantLoginPolicy policy) {
        if (code != null && code.matches("[0-9]{6}")) {
            binding.setLastUsedStep(verifyCode(user, binding.getSecretCipher(), code, binding.getLastUsedStep(), policy));
        } else {
            List<String> remaining = new ArrayList<>(hashes(binding));
            if (code == null || code.length() > 32 || !remaining.remove(MfaCodes.recoveryHash(code))) {
                challenges.fail(user, policy);
            }
            binding.setRecoveryCodes(String.join(",", remaining));
        }
        binding.setLastVerifyTime(LocalDateTime.now());
    }

    private long verifyCode(User user, String encrypted, String code, long lastStep, TenantLoginPolicy policy) {
        String secret = cipher.decrypt(user, encrypted);
        try {
            return MfaCodes.verifyStep(secret, code, lastStep, Instant.now());
        } catch (CommonException e) {
            challenges.fail(user, policy);
            throw e;
        }
    }

    private List<String> hashes(UserMfa binding) {
        return binding.getRecoveryCodes().isEmpty() ? List.of() : List.of(binding.getRecoveryCodes().split(","));
    }

    private List<String> replaceCodes(UserMfa binding) {
        List<String> codes = MfaCodes.recoveryCodes();
        binding.setRecoveryCodes(codes.stream().map(MfaCodes::recoveryHash).collect(Collectors.joining(",")));
        return codes;
    }
}
