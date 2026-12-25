package io.github.yilers.upm.orgsync;

import io.github.yilers.upm.orgsync.OrgSyncProvider.Member;
import io.github.yilers.upm.request.OrgSyncRequest.Rule;

import net.sourceforge.pinyin4j.PinyinHelper;

import java.util.Locale;
import java.util.function.Predicate;

/** 只给新增用户生成账号。纯手机号不可添加数字后缀，否则可能变成别人的手机号。 */
public final class OrgAccounts {
    private static final int ACCOUNT_LIMIT = 50;

    private OrgAccounts() {}

    public static String generate(
            Member user, Rule rule, String domain, Predicate<String> occupied) {
        String mobile = user.mobile();
        if (rule == Rule.PHONE) {
            return mobile.matches("[+]?[0-9]{5,20}") && !occupied.test(mobile) ? mobile : null;
        }
        String prefix =
                switch (rule) {
                    case EMAIL_PREFIX ->
                            user.email().contains("@") ? user.email().split("@", 2)[0] : "";
                    case PHONE_DOMAIN -> mobile;
                    default -> "";
                };
        if (prefix.isBlank()) prefix = pinyin(user.name());
        prefix = prefix.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9._+-]", "");
        if (prefix.isBlank() || domain == null || domain.isBlank()) return null;
        for (int index = 1; index <= 10000; index++) {
            String suffix = (index == 1 ? "" : Integer.toString(index)) + "@" + domain;
            int max = ACCOUNT_LIMIT - suffix.length();
            if (max < 1) return null;
            String candidate = prefix.substring(0, Math.min(prefix.length(), max)) + suffix;
            if (!occupied.test(candidate)) return candidate;
        }
        return null;
    }

    private static String pinyin(String name) {
        StringBuilder result = new StringBuilder();
        for (char ch : name.toCharArray()) {
            String[] values = PinyinHelper.toHanyuPinyinStringArray(ch);
            if (values == null || values.length == 0) result.append(ch);
            else result.append(values[0].replace("u:", "v").replaceFirst("[1-5]$", ""));
        }
        return result.toString();
    }
}
