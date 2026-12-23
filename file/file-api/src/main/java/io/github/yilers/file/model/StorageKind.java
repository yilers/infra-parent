package io.github.yilers.file.model;

/** 存储平台类型，枚举名对应数据库和接口中的 kind。 */
public enum StorageKind {
    /** 服务端本地目录。 */
    LOCAL,
    /** S3 兼容对象存储，包括 RustFS。 */
    S3;

    /** 仅表示平台类型支持预签名，实际能力还需检查客户端。 */
    public boolean supportsPresign() {
        return this == S3;
    }
}
