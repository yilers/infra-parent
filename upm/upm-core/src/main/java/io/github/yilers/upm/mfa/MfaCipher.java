package io.github.yilers.upm.mfa;

import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.web.exception.CommonException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.util.Base64;

/** 验证器种子需要可逆加密。将租户和账号作为附加认证数据，密文不能跨账号使用。 */
@Component
public class MfaCipher {
    private static final int IV_BYTES = 12;
    private static final int TAG_BITS = 128;
    private static final int KEY_BYTES = 32;
    private final String masterKey;

    public MfaCipher(@Value("${upm.mfa.secret-key:}") String masterKey) {
        this.masterKey = masterKey;
    }

    /** 允许未启用 MFA 的部署不配置主密钥，开启强制策略前必须检查。 */
    public void checkKey() {
        key();
    }

    private SecretKeySpec key() {
        try {
            byte[] bytes = Base64.getDecoder().decode(masterKey);
            if (bytes.length == KEY_BYTES) {
                return new SecretKeySpec(bytes, "AES");
            }
        } catch (IllegalArgumentException ignored) {
            // 配置错误统一提示，不泄露原始密钥。
        }
        throw new CommonException(UpmMessage.MFA_KEY);
    }

    public String encrypt(User user, String secret) {
        byte[] iv = MfaCodes.randomBytes(IV_BYTES);
        byte[] data = crypt(user, Cipher.ENCRYPT_MODE, iv, secret.getBytes(StandardCharsets.US_ASCII));
        return Base64.getEncoder().encodeToString(ByteBuffer.allocate(iv.length + data.length)
                .put(iv).put(data).array());
    }

    public String decrypt(User user, String encrypted) {
        byte[] data;
        try {
            data = Base64.getDecoder().decode(encrypted);
        } catch (IllegalArgumentException e) {
            throw new CommonException(UpmMessage.MFA_KEY);
        }
        if (data.length <= IV_BYTES + TAG_BITS / Byte.SIZE) {
            throw new CommonException(UpmMessage.MFA_KEY);
        }
        ByteBuffer buffer = ByteBuffer.wrap(data);
        byte[] iv = new byte[IV_BYTES];
        buffer.get(iv);
        byte[] body = new byte[buffer.remaining()];
        buffer.get(body);
        return new String(crypt(user, Cipher.DECRYPT_MODE, iv, body), StandardCharsets.US_ASCII);
    }

    private byte[] crypt(User user, int mode, byte[] iv, byte[] data) {
        try {
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(mode, key(), new GCMParameterSpec(TAG_BITS, iv));
            cipher.updateAAD((user.getTenantId() + ":" + user.getId()).getBytes(StandardCharsets.US_ASCII));
            return cipher.doFinal(data);
        } catch (GeneralSecurityException e) {
            throw new CommonException(UpmMessage.MFA_KEY);
        }
    }
}
