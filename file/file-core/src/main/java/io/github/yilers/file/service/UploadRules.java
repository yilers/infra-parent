package io.github.yilers.file.service;

import static io.github.yilers.file.service.FileAccess.require;

import io.github.yilers.file.entity.FileConfig;
import io.github.yilers.file.entity.FileTask;
import io.github.yilers.file.model.Upload.Channel;
import io.github.yilers.file.model.Upload.Mode;

import java.util.Arrays;
import java.util.UUID;
import java.util.regex.Pattern;

/** 前端参数仅作为偏好，最终模式、分片数及大小均由服务端核定。 */
public final class UploadRules {
    public static final long MIB = 1024L * 1024;
    public static final long DEFAULT_PART = 10 * MIB;
    public static final long AUTO_THRESHOLD = 50 * MIB;
    public static final long MAX_PARTS = 10_000;
    public static final long MIN_PART_SIZE = 5 * MIB;
    public static final long MAX_PART_SIZE = 64 * MIB;
    public static final long MAX_FILE_SIZE = MAX_PART_SIZE * MAX_PARTS;

    /** S3 单次 PUT 的大小上限，超过后必须分片。 */
    public static final long MAX_DIRECT_SIZE = 5 * 1024 * MIB;

    public static final int SIGN_BATCH = 20;

    private static final Pattern SAFE_EXTENSION = Pattern.compile("[a-zA-Z0-9_-]+");
    private static final int MAX_FILENAME_LENGTH = 255;

    private UploadRules() {}

    /** 允许目录前缀以单个斜杠结尾。生成对象键时也处理旧配置，避免改变已有对象的路径。 */
    public static String normalizePrefix(String prefix) {
        if (prefix == null || prefix.isEmpty()) return "";
        require(
                prefix.matches("[a-zA-Z0-9_/-]{1,160}")
                        && !prefix.startsWith("/")
                        && !prefix.contains("//"),
                "目录前缀应为相对路径，不能以 / 开头或包含连续的 /");
        return prefix.endsWith("/") ? prefix.substring(0, prefix.length() - 1) : prefix;
    }

    /** 物理文件仅沿用最后一段安全扩展名，隐藏文件、无后缀文件及异常后缀使用纯 UUID。 */
    public static String storageFilename(String fileName) {
        String id = UUID.randomUUID().toString();
        int dot = fileName.lastIndexOf('.');
        if (dot <= 0 || id.length() + fileName.length() - dot > MAX_FILENAME_LENGTH) return id;
        String extension = fileName.substring(dot + 1);
        return SAFE_EXTENSION.matcher(extension).matches() ? id + "." + extension : id;
    }

    public static void validate(FileConfig config, String name, long size) {
        require(
                name != null
                        && !name.isBlank()
                        && name.length() <= MAX_FILENAME_LENGTH
                        && name.chars()
                                .noneMatch(c -> c == '/' || c == '\\' || Character.isISOControl(c)),
                "文件名无效");
        require(size > 0 && size <= config.getMaxBytes(), "文件大小超出配置范围");
        int dot = name.lastIndexOf('.');
        String extensions = config.getExtensions();
        require(
                "*".equals(extensions)
                        || (dot > 0
                                && Arrays.stream(extensions.split(","))
                                        .anyMatch(
                                                ext ->
                                                        ext.equalsIgnoreCase(
                                                                name.substring(dot + 1)))),
                "不允许该文件扩展名");
    }

    public static Mode select(
            FileConfig config, Mode requested, long size, boolean supportsPresign) {
        Channel channel = config.getMode();
        boolean direct = supportsPresign && (channel == Channel.DIRECT || channel == Channel.BOTH);
        boolean server = channel == Channel.SERVER || channel == Channel.BOTH;
        if (requested == null || requested == Mode.AUTO) {
            if (direct) return size >= AUTO_THRESHOLD ? Mode.DIRECT_MULTIPART : Mode.DIRECT;
            require(server, "存储平台不支持预签名");
            return size >= AUTO_THRESHOLD ? Mode.SERVER_MULTIPART : Mode.SERVER;
        }
        require(requested.direct() ? direct : server, "此配置不允许所选上传方式");
        require(requested != Mode.DIRECT || size <= MAX_DIRECT_SIZE, "请使用分片上传");
        return requested;
    }

    public static long partSize(Long requested, long size) {
        long bytes = requested == null ? DEFAULT_PART : requested;
        require(bytes >= MIN_PART_SIZE && bytes <= MAX_PART_SIZE, "分片大小应为5至64 MiB");
        return Math.max(bytes, Math.ceilDiv(size, MAX_PARTS));
    }

    public static long expected(FileTask task, int number) {
        require(
                number >= 1 && number <= Math.ceilDiv(task.getFileSize(), task.getPartSize()),
                "分片编号越界");
        return Math.min(task.getPartSize(), task.getFileSize() - (number - 1) * task.getPartSize());
    }
}
