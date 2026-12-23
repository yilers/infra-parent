package io.github.yilers.file.controller;

import io.github.yilers.file.service.FileService;

import jakarta.servlet.http.HttpServletResponse;

import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpRange;

import java.io.IOException;
import java.nio.charset.StandardCharsets;

/** 二进制响应仅开放单段 Range，默认按附件下载，避免同源执行用户上传的 HTML。 */
final class FileDownload {
    private FileDownload() {}

    static void write(FileService service, Long id, String range, HttpServletResponse response)
            throws IOException {
        write(service, id, range, response, false);
    }

    static void write(
            FileService service,
            Long id,
            String range,
            HttpServletResponse response,
            boolean preview)
            throws IOException {
        var file = service.findById(id);
        long size = file.getFileSize(), offset = 0, length = size;
        response.setHeader("Accept-Ranges", "bytes");
        response.setHeader("X-Content-Type-Options", "nosniff");
        response.setHeader("Cache-Control", "private, no-store");
        if (range != null) {
            try {
                var ranges = HttpRange.parseRanges(range);
                if (ranges.size() != 1) throw new IllegalArgumentException();
                var item = ranges.getFirst();
                offset = item.getRangeStart(size);
                long end = item.getRangeEnd(size);
                if (offset < 0 || offset > end || end >= size) throw new IllegalArgumentException();
                length = end - offset + 1;
                response.setStatus(206);
                response.setHeader("Content-Range", "bytes " + offset + "-" + end + "/" + size);
            } catch (IllegalArgumentException e) {
                response.setStatus(416);
                response.setHeader("Content-Range", "bytes */" + size);
                return;
            }
        }
        var filename = file.getFileName();
        String suffix =
                filename.substring(filename.lastIndexOf('.') + 1)
                        .toLowerCase(java.util.Locale.ROOT);
        String type =
                preview
                        ? switch (suffix) {
                            case "jpg", "jpeg" -> "image/jpeg";
                            case "png" -> "image/png";
                            case "webp" -> "image/webp";
                            case "txt" -> "text/plain;charset=UTF-8";
                            default -> null;
                        }
                        : null;
        response.setHeader("Content-Security-Policy", "sandbox; default-src 'none'");
        response.setContentType(type == null ? "application/octet-stream" : type);
        response.setHeader(
                "Content-Disposition",
                (type == null ? ContentDisposition.attachment() : ContentDisposition.inline())
                        .filename(file.getFileName(), StandardCharsets.UTF_8)
                        .build()
                        .toString());
        response.setContentLengthLong(length);
        service.download(id, response.getOutputStream(), offset, length);
    }
}
