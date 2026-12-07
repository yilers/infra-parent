package io.github.yilers.api.permission.field;

import java.util.List;
import java.util.stream.Stream;

/** 当前调用人的有效字段限制，多个角色取最严格的限制。 */
public record FieldAccess(FieldViewMode viewMode, List<FieldMaskRule> maskRules) {
    public static final FieldAccess HIDDEN = new FieldAccess(FieldViewMode.HIDDEN, List.of());
    public static final FieldAccess FULL = new FieldAccess(FieldViewMode.FULL, List.of());

    public FieldAccess {
        maskRules = List.copyOf(maskRules);
        if (viewMode == null || (viewMode == FieldViewMode.MASKED) != !maskRules.isEmpty()) {
            throw new IllegalArgumentException("字段查看方式和遮盖规则不匹配");
        }
    }

    public FieldAccess restrict(FieldAccess other) {
        if (viewMode == FieldViewMode.HIDDEN || other.viewMode == FieldViewMode.HIDDEN) {
            return HIDDEN;
        }
        if (viewMode == FieldViewMode.FULL) {
            return other;
        }
        if (other.viewMode == FieldViewMode.FULL) {
            return this;
        }
        return new FieldAccess(FieldViewMode.MASKED,
                Stream.concat(maskRules.stream(), other.maskRules.stream()).distinct().toList());
    }
}
