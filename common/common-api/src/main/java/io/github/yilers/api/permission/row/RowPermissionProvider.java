package io.github.yilers.api.permission.row;

/** 由宿主根据可信用户和当前租户计算有效行范围。 */
@FunctionalInterface
public interface RowPermissionProvider {

    /** 资源编码可以为空，此时使用宿主的默认行范围。 */
    RowScope resolve(long userId, String resourceCode);
}
