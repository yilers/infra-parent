package io.github.yilers.file.model;

import java.util.*;

/** 预览和列表筛选共用白名单。HTML、SVG 等主动内容只能下载，Markdown 和 JSON 只按文本展示。 */
public enum FileCategory {
    IMAGE(
            Map.of(
                    "jpg",
                    "image/jpeg",
                    "jpeg",
                    "image/jpeg",
                    "png",
                    "image/png",
                    "webp",
                    "image/webp",
                    "gif",
                    "image/gif",
                    "avif",
                    "image/avif")),
    VIDEO(
            Map.of(
                    "mp4",
                    "video/mp4",
                    "webm",
                    "video/webm",
                    "ogv",
                    "video/ogg",
                    "mov",
                    "video/quicktime")),
    AUDIO(
            Map.of(
                    "mp3",
                    "audio/mpeg",
                    "ogg",
                    "audio/ogg",
                    "wav",
                    "audio/wav",
                    "m4a",
                    "audio/mp4",
                    "flac",
                    "audio/flac",
                    "aac",
                    "audio/aac")),
    PDF(Map.of("pdf", "application/pdf")),
    TEXT(Map.of("txt", "text/plain", "md", "text/plain", "json", "text/plain")),
    OTHER(Map.of());

    private final Map<String, String> contentTypes;

    FileCategory(Map<String, String> contentTypes) {
        this.contentTypes = contentTypes;
    }

    public Set<String> extensions() {
        return contentTypes.keySet();
    }

    public static String extension(String name) {
        int dot = name.lastIndexOf('.');
        return dot <= 0 ? "" : name.substring(dot + 1).toLowerCase(Locale.ROOT);
    }

    public static FileCategory of(String name) {
        String ext = extension(name);
        for (var category : values()) if (category.contentTypes.containsKey(ext)) return category;
        return OTHER;
    }

    public static String contentType(String name) {
        return of(name).contentTypes.get(extension(name));
    }
}
