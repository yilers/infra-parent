package io.github.yilers.upm.mfa;

import io.github.yilers.upm.entity.User;
import io.github.yilers.web.exception.CommonException;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.Base64;

import static org.junit.jupiter.api.Assertions.*;

class MfaCodesTest {
    /** RFC 6238 附录 B 的 SHA-1 测试向量，取六位动态码。 */
    @Test
    void acceptsClockSkewButRejectsReplayAndMalformedCodes() {
        String seed = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";
        Instant now = Instant.ofEpochSecond(59);
        assertEquals(1, MfaCodes.verifyStep(seed, "287082", -1, now));
        assertEquals(1, MfaCodes.verifyStep(seed, "287082", -1, now.plusSeconds(30)));
        assertThrows(CommonException.class, () -> MfaCodes.verifyStep(seed, "287082", 1, now));
        assertThrows(CommonException.class, () -> MfaCodes.verifyStep(seed, "287082", -1, now.plusSeconds(60)));
        assertThrows(CommonException.class, () -> MfaCodes.verifyStep(seed, "28708", -1, now));
        assertEquals(37037036, MfaCodes.verifyStep(seed, "081804", -1, Instant.ofEpochSecond(1111111109)));
    }

    @Test
    void bindsAuthenticatedCiphertextToTenantAndUser() {
        User user = new User();
        user.setTenantId(1L);
        user.setId(10L);
        MfaCipher cipher = new MfaCipher(Base64.getEncoder().encodeToString(MfaCodes.randomBytes(32)));
        String secret = MfaCodes.seed();
        String encrypted = cipher.encrypt(user, secret);
        assertNotEquals(encrypted, cipher.encrypt(user, secret));
        assertEquals(secret, cipher.decrypt(user, encrypted));
        user.setTenantId(2L);
        assertThrows(CommonException.class, () -> cipher.decrypt(user, encrypted));
        user.setTenantId(1L);
        user.setId(11L);
        assertThrows(CommonException.class, () -> cipher.decrypt(user, encrypted));
        assertThrows(CommonException.class, new MfaCipher("")::checkKey);
    }

    @Test
    void recoveryCodesArePrintableAndOnlyDigestIsStored() {
        var codes = MfaCodes.recoveryCodes();
        assertEquals(8, codes.stream().distinct().count());
        for (String code : codes) {
            assertTrue(code.matches("([A-Z2-7]{4}-){3}[A-Z2-7]{4}"));
            assertEquals(64, MfaCodes.recoveryHash(code).length());
            assertEquals(MfaCodes.recoveryHash(code), MfaCodes.recoveryHash(code.replace("-", "")));
        }
    }
}
