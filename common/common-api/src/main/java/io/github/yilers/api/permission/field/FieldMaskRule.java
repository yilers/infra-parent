package io.github.yilers.api.permission.field;

import java.util.List;

/** 一个角色对字段的遮盖规则，位置从 1 开始，包含起止位。 */
public record FieldMaskRule(Mode mode, Integer start, Integer end, Integer count) {

    public static final int MAX_POSITIONS = 1000;

    public FieldMaskRule {
        boolean valid = mode == Mode.MIDDLE
                ? validPosition(count) && start == null && end == null
                : mode != null && validPosition(start) && validPosition(end) && start <= end && count == null;
        if (!valid) {
            throw new IllegalArgumentException("字段遮盖范围无效");
        }
    }

    private static boolean validPosition(Integer position) {
        return position != null && position > 0 && position <= MAX_POSITIONS;
    }

    /** 合并所有角色需要遮盖的位置，越界时完整覆盖该值。 */
    public static String mask(Object value, List<FieldMaskRule> rules) {
        if (value == null) {
            return null;
        }
        int[] characters = value.toString().codePoints().toArray();
        for (FieldMaskRule rule : rules) {
            int length = characters.length;
            int from;
            int to;
            switch (rule.mode()) {
                case FROM_START -> {
                    from = rule.start() - 1;
                    to = rule.end();
                }
                case FROM_END -> {
                    from = length - rule.end();
                    to = length - rule.start() + 1;
                }
                default -> {
                    from = Math.floorDiv(length - rule.count(), 2);
                    to = from + rule.count();
                }
            }
            if (from < 0 || to > length) {
                return "***";
            }
            java.util.Arrays.fill(characters, from, to, '*');
        }
        return new String(characters, 0, characters.length);
    }

    public enum Mode {
        MIDDLE, FROM_START, FROM_END
    }
}
