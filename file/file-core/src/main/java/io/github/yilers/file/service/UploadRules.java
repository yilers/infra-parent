package io.github.yilers.file.service;

import static io.github.yilers.file.service.FileAccess.require;

import io.github.yilers.file.entity.FileConfig;
import io.github.yilers.file.entity.FileTask;
import io.github.yilers.file.model.Upload.Channel;
import io.github.yilers.file.model.Upload.Mode;

import io.github.yilers.x.file.storage.core.FileStorageSupportInfo;
import io.github.yilers.x.file.storage.core.upload.MultipartUploadSupportInfo;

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

    /** 自动模式优先使用可用的直传方式，大文件优先分片。 */
    public static Mode select(FileConfig config, Mode requested, long size, FileStorageSupportInfo support) {
        Channel channel = config.getMode();
        boolean server = channel == Channel.SERVER || channel == Channel.BOTH;
        boolean direct = channel == Channel.DIRECT || channel == Channel.BOTH;
        var signing = support.getPresignedUrlSupportInfo();
        var parts = support.getMultipartUpload();
        boolean multipart = Boolean.TRUE.equals(parts.getIsSupport())
                && Boolean.TRUE.equals(parts.getIsSupportListParts())
                && Boolean.TRUE.equals(parts.getIsSupportAbort());
        // 单段直传确认时需要复制最终对象；分片直传需要逐片签名和续传对账。
        boolean singleDirect = direct && support.isSameCopy()
                && Boolean.TRUE.equals(signing.getIsSupportUpload()) && size <= MAX_DIRECT_SIZE;
        boolean partDirect = direct && multipart && Boolean.TRUE.equals(signing.getIsSupportUploadPart());
        if (requested == null || requested == Mode.AUTO) {
            if (partDirect && (size >= AUTO_THRESHOLD || !singleDirect)) return Mode.DIRECT_MULTIPART;
            if (singleDirect) return Mode.DIRECT;
            require(server, "存储平台不支持所需的预签名上传方式");
            return size >= AUTO_THRESHOLD && multipart ? Mode.SERVER_MULTIPART : Mode.SERVER;
        }
        require(switch (requested) {
            case DIRECT -> singleDirect;
            case DIRECT_MULTIPART -> partDirect;
            case SERVER -> server;
            case SERVER_MULTIPART -> server && multipart;
            default -> false;
        }, "配置或存储平台不支持所选上传方式");
        return requested;
    }

    /** 同时满足业务限制与平台已声明的限制；未声明的限制沿用系统默认值。 */
    public static long partSize(Long requested, long size, MultipartUploadSupportInfo limits) {
        long min = limits.getMinPartSize() == null ? MIN_PART_SIZE : Math.max(MIN_PART_SIZE, limits.getMinPartSize());
        long max = limits.getMaxPartSize() == null ? MAX_PART_SIZE : Math.min(MAX_PART_SIZE, limits.getMaxPartSize());
        long count = limits.getMaxPartCount() == null ? MAX_PARTS : Math.min(MAX_PARTS, limits.getMaxPartCount());
        if (limits.getMaxPartNumber() != null) count = Math.min(count, limits.getMaxPartNumber());
        require(count > 0 && min <= max && (limits.getMinPartNumber() == null || limits.getMinPartNumber() <= 1),
                "存储平台分片限制与上传配置不兼容");
        require(limits.getMaxFileSize() == null || size <= limits.getMaxFileSize(), "文件大小超过平台限制");
        long bytes = requested == null ? Math.clamp(DEFAULT_PART, min, max) : requested;
        require(bytes >= min && bytes <= max, "分片大小超出配置或平台范围");
        bytes = Math.max(bytes, Math.ceilDiv(size, count));
        require(bytes <= max, "文件超过平台可上传的分片数量");
        long last = size % bytes;
        require(!Boolean.FALSE.equals(limits.getLastPartAllowSmaller()) || last == 0 || last >= min,
                "末片大小不满足平台要求");
        return bytes;
    }

    public static long expected(FileTask task, int number) {
        require(
                number >= 1 && number <= Math.ceilDiv(task.getFileSize(), task.getPartSize()),
                "分片编号越界");
        return Math.min(task.getPartSize(), task.getFileSize() - (number - 1) * task.getPartSize());
    }
}
