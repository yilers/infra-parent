package io.github.yilers.api.permission.row;

import java.util.Collection;
import java.util.Objects;
import java.util.Set;

/** 公共行范围只描述结果，部门树和角色策略由宿主负责计算。 */
public record RowScope(Kind kind, Set<Long> departmentIds) {

    public static final RowScope ALL = new RowScope(Kind.ALL, Set.of());
    public static final RowScope SELF = new RowScope(Kind.SELF, Set.of());
    public static final RowScope NONE = new RowScope(Kind.NONE, Set.of());

    public RowScope {
        Objects.requireNonNull(kind, "kind");
        departmentIds = Set.copyOf(departmentIds);
        boolean hasDepartments = !departmentIds.isEmpty();
        if ((kind == Kind.DEPARTMENTS) != hasDepartments) {
            throw new IllegalArgumentException("仅部门范围需要提供非空部门集合");
        }
    }

    /** 空部门集合表示无可访问记录。 */
    public static RowScope departments(Collection<Long> departmentIds) {
        return departmentIds.isEmpty() ? NONE : new RowScope(Kind.DEPARTMENTS, Set.copyOf(departmentIds));
    }

    public enum Kind {
        ALL, DEPARTMENTS, SELF, NONE
    }
}
