package io.github.yilers.upm.mfa;

import cn.hutool.v7.core.codec.binary.Base32;
import cn.hutool.v7.crypto.digest.otp.TOTP;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.web.exception.CommonException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;
import java.util.stream.IntStream;

/** 动态码和一次性恢复码。每个绑定使用独立的随机种子。 */
public final class MfaCodes {
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final Duration STEP = Duration.ofSeconds(30);
    private static final int SEED_BYTES = 20;
    private static final int RECOVERY_COUNT = 8;
    private static final int RECOVERY_BYTES = 10;
    private static final int CHALLENGE_BYTES = 32;

    private MfaCodes() {
    }

    public static byte[] randomBytes(int size) {
        byte[] value = new byte[size];
        RANDOM.nextBytes(value);
        return value;
    }

    public static String challengeId() {
        return HexFormat.of().formatHex(randomBytes(CHALLENGE_BYTES));
    }

    public static String seed() {
        return Base32.encode(randomBytes(SEED_BYTES));
    }

    /** 允许前后一个时间步的时钟误差，已消费的时间步不能再次使用。 */
    public static long verifyStep(String secret, String code, long lastStep, Instant now) {
        if (code != null && code.matches("[0-9]{6}")) {
            TOTP generator = new TOTP(STEP, Base32.decode(secret));
            long current = now.getEpochSecond() / STEP.toSeconds();
            int value = Integer.parseInt(code);
            for (long step = current + 1; step >= current - 1 && step > lastStep; step--) {
                if (generator.generate(Instant.ofEpochSecond(step * STEP.toSeconds())) == value) {
                    return step;
                }
            }
        }
        throw new CommonException(UpmMessage.MFA_INVALID);
    }

    /** 每个恢复码含 80 位随机数，分组只用于方便抄写。 */
    public static List<String> recoveryCodes() {
        return IntStream.range(0, RECOVERY_COUNT)
                .mapToObj(i -> Base32.encode(randomBytes(RECOVERY_BYTES)).replaceAll("(.{4})(?!$)", "$1-"))
                .toList();
    }

    public static String recoveryHash(String code) {
        return digest(code.strip().replace("-", "").toUpperCase(Locale.ROOT));
    }

    public static String digest(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
