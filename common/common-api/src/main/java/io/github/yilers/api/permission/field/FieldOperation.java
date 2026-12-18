package io.github.yilers.api.permission.field;

/** 字段使用场景，用于区分权限不足时的提示。 */
public enum FieldOperation {
    /** 完整访问字段。 */
    ACCESS,
    /** 按字段筛选或排序。 */
    QUERY,
    /** 新增或修改时提交字段。 */
    UPDATE
}
