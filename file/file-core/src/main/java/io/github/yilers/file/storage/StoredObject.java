package io.github.yilers.file.storage;

import static io.github.yilers.file.service.FileAccess.require;

import io.github.yilers.file.model.Upload.Signed;
import io.github.yilers.x.file.storage.core.*;
import io.github.yilers.x.file.storage.core.upload.FilePartInfo;

import org.springframework.http.HttpMethod;

import java.io.*;
import java.security.*;
import java.time.*;
import java.util.*;

/** 对象键全部由服务端生成，业务文件名永远不参与路径拼接。 */
public record StoredObject(FileStorageService client, FileInfo info) {
    public StoredObject(FileStorageService client, String key, Long size, String uploadId) {
        this(
                client,
                new FileInfo()
                        .setPlatform(client.getProperties().getDefaultPlatform())
                        .setBasePath("")
                        .setPath(key.substring(0, key.lastIndexOf('/') + 1))
                        .setFilename(key.substring(key.lastIndexOf('/') + 1))
                        .setUrl(key)
                        .setSize(size)
                        .setUploadId(uploadId)
                        .setContentType("application/octet-stream"));
    }

    /** 使用预签名返回的浏览器请求头，禁止将宿主的 Authorization 带到存储端。 */
    public Signed sign(HttpMethod method, Integer number, int seconds) {
        return sign(method, number, seconds, null);
    }

    /** 覆盖 GET 响应类型的参数必须参与签名，兼容历史对象的 octet-stream 元数据。 */
    public Signed preview(String type, int seconds) {
        return sign(HttpMethod.GET, null, seconds, type);
    }

    private Signed sign(HttpMethod method, Integer number, int seconds, String type) {
        var expiration = Instant.now().plusSeconds(seconds);
        var pre =
                number == null
                        ? client.generatePresignedUrl()
                                .setPath(info.getPath())
                                .setFilename(info.getFilename())
                                .setMethod(method.name())
                        : client.generateUploadPartPresignedUrl(info).setPartNumber(number);
        if (type != null) {
            pre.putQueryParams("response-content-type", type);
            pre.putQueryParams("response-content-disposition", "inline");
        }
        var signed = pre.setExpiration(Date.from(expiration)).generatePresignedUrl();
        require(signed.isBrowserCompatible(), "当前平台不支持浏览器直接访问");
        return new Signed(
                number,
                signed.getUrl(),
                signed.getClientHeaders(),
                LocalDateTime.ofInstant(expiration, ZoneId.systemDefault()));
    }

    /** 统一按字节区间输出，供登录下载与已验票的本地媒体播放使用。 */
    public void read(OutputStream output, long offset, long length) {

        client.download(info)
                .inputStream(
                        in -> {
                            try {
                                in.skipNBytes(offset);
                                byte[] buffer = new byte[64 * 1024];
                                long remaining = length;
                                while (remaining > 0) {
                                    int read =
                                            in.read(
                                                    buffer,
                                                    0,
                                                    (int) Math.min(remaining, buffer.length));
                                    if (read < 0) throw new EOFException("文件内容不完整");
                                    output.write(buffer, 0, read);
                                    remaining -= read;
                                }
                            } catch (IOException e) {
                                throw new UncheckedIOException(e);
                            }
                        });
    }

    /** 客户端确认可能丢失，恢复及合并前按平台实际记录对账，包含超过一页的对象。 */
    public List<FilePartInfo> parts() {
        var result = new TreeMap<Integer, FilePartInfo>();
        int marker = 0;
        while (true) {
            var page =
                    client.listParts(info)
                            .setPartNumberMarker(marker)
                            .setMaxParts(1000)
                            .listParts();
            for (var part : page.getList()) result.put(part.getPartNumber(), part);
            if (!Boolean.TRUE.equals(page.getIsTruncated()))
                return new ArrayList<>(result.values());
            require(
                    page.getNextPartNumberMarker() != null
                            && page.getNextPartNumberMarker() > marker,
                    "存储平台分片游标异常");
            marker = page.getNextPartNumberMarker();
        }
    }

    public static MessageDigest digest() {
        try {
            return MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** 分片 ETag 不是整文件摘要，启用秒传时通过流式校验建立可信记录。 */
    public String checksum() {
        var digest = digest();
        client.download(info)
                .outputStream(new DigestOutputStream(OutputStream.nullOutputStream(), digest));
        return HexFormat.of().formatHex(digest.digest());
    }
}
