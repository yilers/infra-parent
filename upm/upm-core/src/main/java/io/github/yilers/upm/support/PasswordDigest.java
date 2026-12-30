package io.github.yilers.upm.support;

import org.bouncycastle.crypto.digests.SM3Digest;

import java.nio.charset.StandardCharsets;
import java.util.HexFormat;
import java.util.regex.Pattern;

/** UPM 密码接口统一使用小写十六进制 SM3 摘要，入库前仍须经过 BCrypt。 */
public final class PasswordDigest {

    private static final Pattern FORMAT = Pattern.compile("[0-9a-f]{64}");

    private PasswordDigest() {
    }

    /** 处理由服务端接收或生成的明文初始密码。 */
    public static String sm3(String password) {
        byte[] input = password.getBytes(StandardCharsets.UTF_8);
        SM3Digest digest = new SM3Digest();
        digest.update(input, 0, input.length);
        byte[] output = new byte[digest.getDigestSize()];
        digest.doFinal(output, 0);
        return HexFormat.of().formatHex(output);
    }

    public static boolean isValid(String digest) {
        return digest != null && FORMAT.matcher(digest).matches();
    }
}
