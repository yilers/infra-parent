package io.github.yilers.file.controller;

import static org.junit.jupiter.api.Assertions.*;

import io.github.yilers.file.entity.FileInfo;
import io.github.yilers.file.model.FileCategory;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletResponse;

import java.io.*;

class FilePreviewTest {
    private MockHttpServletResponse read(String name, String range) throws IOException {
        var file = new FileInfo();
        file.setFileSize(6L);
        file.setFileName(name);
        var response = new MockHttpServletResponse();
        FileDownload.write(
                file,
                (out, start, length) -> {
                    try {
                        out.write("abcdef".getBytes(), (int) start, (int) length);
                    } catch (IOException ex) {
                        throw new UncheckedIOException(ex);
                    }
                },
                range,
                response,
                true);
        return response;
    }

    @Test
    void seekAndRange() throws IOException {
        var partial = read("a.MP4", "bytes=1-3");
        assertEquals(206, partial.getStatus());
        assertEquals("video/mp4", partial.getContentType());
        assertEquals("bytes 1-3/6", partial.getHeader("Content-Range"));
        assertEquals("bcd", partial.getContentAsString());
        assertEquals(416, read("a.mp3", "bytes=8-").getStatus());
        assertEquals("abcdef", read("a.md", "bytes=0-1048575").getContentAsString());
    }

    @Test
    void safeTypes() throws IOException {
        assertEquals(FileCategory.IMAGE, FileCategory.of("report.GIF"));
        assertEquals("application/pdf", read("a.pdf", null).getContentType());
        assertEquals("audio/mpeg", read("a.mp3", null).getContentType());
        for (String name : new String[] {"a.html", "a.svg", "x.png.exe", "README"}) {
            var attachment = read(name, null);
            assertEquals("application/octet-stream", attachment.getContentType());
            assertTrue(attachment.getHeader("Content-Disposition").startsWith("attachment"));
        }
    }
}
