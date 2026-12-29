package io.github.yilers.file.model;

/** 存储平台类型，枚举名对应数据库和接口中的 kind。 */
public enum StorageKind {
    /** 服务端本地目录。 */
    LOCAL,
    /** S3 兼容对象存储，包括 RustFS。 */
    S3;

    /**
     * @deprecated 只表示平台类型。配置校验和上传模式选择应查询实际客户端的平台能力。
     */
    @Deprecated
    public boolean supportsPresign() {
        return this == S3;
    }
}
