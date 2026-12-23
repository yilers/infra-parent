package io.github.yilers.file.model;

import io.github.yilers.file.entity.FileInfo;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

/** 上传协议。调用方只持有文件或任务 ID，不接触存储平台的认证信息。 */
public final class Upload {
    private Upload() {}

    /** 秒传只用于标识文件来源，不能作为请求的上传模式。 */
    public static final String INSTANT = "INSTANT";

    /** 配置允许的上传通道，与单次上传实际使用的模式分开。 */
    public enum Channel {
        SERVER,
        DIRECT,
        BOTH
    }

    /** 调用方可请求的上传模式。 */
    public enum Mode {
        AUTO,
        SERVER,
        DIRECT,
        SERVER_MULTIPART,
        DIRECT_MULTIPART;

        public boolean multipart() {
            return this == SERVER_MULTIPART || this == DIRECT_MULTIPART;
        }

        public boolean direct() {
            return this == DIRECT || this == DIRECT_MULTIPART;
        }
    }

    public enum Status {
        UPLOADING,
        COMPLETED,
        ABORTED
    }

    /** size、partSize 单位均为字节。未指定 configCode 时使用租户默认配置。 */
    public record Init(
            String configCode,
            String fileName,
            long size,
            String sha256,
            Mode mode,
            Long partSize,
            String requestId,
            boolean skipInstant) {}

    /** 上传完成或命中秒传时直接返回 file，普通后端上传不创建跨请求任务。 */
    public record Plan(
            Mode mode, Long taskId, Long partSize, List<Integer> uploaded, FileInfo file) {}

    /** 同时用于刷新签名和恢复进度，普通直传无需分片序号。 */
    public record Task(Long taskId, List<Integer> numbers) {}

    public record Signed(
            Integer partNumber, String url, Map<String, String> headers, LocalDateTime expiresAt) {}

    /** 机器上传的 meta 部分，原始文件名只读取此处已签名的字段。 */
    public record Metadata(
            String configCode,
            String fileName,
            String requestId,
            Long taskId,
            Integer partNumber) {}
}
