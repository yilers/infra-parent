package io.github.yilers.file;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import io.github.yilers.file.entity.*;
import io.github.yilers.file.model.StorageKind;
import io.github.yilers.file.model.Upload.Channel;
import io.github.yilers.file.model.Upload.Mode;
import io.github.yilers.file.service.UploadRules;
import io.github.yilers.file.storage.*;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.x.file.storage.core.FileInfo;
import io.github.yilers.x.file.storage.core.FileStorageService;
import io.github.yilers.x.file.storage.core.upload.FilePartInfo;
import io.github.yilers.x.file.storage.core.upload.FilePartInfoList;
import io.github.yilers.x.file.storage.core.upload.ListPartsPretreatment;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.http.HttpMethod;

import java.io.*;
import java.nio.file.Path;
import java.util.*;

class FileStorageTest {
    @Test
    void localPartsResumeAndMerge(@TempDir Path root) throws IOException {
        var registry = new StorageRegistry(root.toString(), "", new StorageSecretCipher(""));
        var config = new FilePlatformConfig();
        config.setTenantId(1L);
        config.setId(2L);
        config.setKind(StorageKind.LOCAL);
        config.setVersion(1);
        try {
            registry.test(config);
            var sdk = registry.client(config);
            var rules = new FileConfig();
            rules.setMode(Channel.BOTH);
            var support = sdk.getFileStorageSupportInfo();
            assertEquals(Mode.SERVER_MULTIPART, UploadRules.select(rules, Mode.AUTO, UploadRules.AUTO_THRESHOLD, support));
            assertThrows(CommonException.class, () -> UploadRules.select(rules, Mode.DIRECT, 1, support));
            var remote =
                    sdk.initiateMultipartUpload()
                            .setPath("1/")
                            .setSaveFilename("object")
                            .setOriginalFilename("a.txt")
                            .setContentType("application/octet-stream")
                            .setSize(6L)
                            .init();
            var target = new StoredObject(sdk, "1/object", 6L, remote.getUploadId());
            assertFalse(sdk.exists(target.info()));
            sdk.uploadPart(target.info(), 2, new ByteArrayInputStream("def".getBytes()), 3L)
                    .upload();
            assertEquals(2, target.parts().getFirst().getPartNumber());
            sdk.uploadPart(target.info(), 1, new ByteArrayInputStream("abc".getBytes()), 3L)
                    .upload();
            sdk.completeMultipartUpload(target.info()).setPartInfoList(target.parts()).complete();
            var middle = new ByteArrayOutputStream();
            target.read(middle, 2, 3);
            assertEquals("cde", middle.toString(java.nio.charset.StandardCharsets.UTF_8));
            assertEquals(6L, sdk.getFile(target.info()).getSize());
            assertEquals(
                    "bef57ec7f53a6d40beb640a780a639c83bc29ac8a9816f1fc6c5c6dcd93c4721",
                    target.checksum());
            assertTrue(sdk.delete(target.info()));
        } finally {
            registry.close();
        }
    }

    @Test
    void completeListingKeepsLatestPartInOrder() {
        var sdk = mock(FileStorageService.class);
        var target = new StoredObject(sdk, new FileInfo());
        var query = mock(ListPartsPretreatment.class);
        when(sdk.listParts(target.info())).thenReturn(query);
        var first = new FilePartInfo().setPartNumber(1);
        var old = new FilePartInfo().setPartNumber(2).setETag("old");
        var latest = new FilePartInfo().setPartNumber(2).setETag("new");
        var result = new FilePartInfoList().setList(List.of(old, latest, first));
        when(query.listAllParts()).thenReturn(result);

        assertEquals(List.of(first, latest), target.parts());
    }

    @Test
    void rustfsSigningUsesPublicEndpoint() {
        var cipher = new StorageSecretCipher(Base64.getEncoder().encodeToString(new byte[32]));
        var registry =
                new StorageRegistry(".", "http://rustfs:9000,https://objects.example.org", cipher);
        var config = new FilePlatformConfig();
        config.setTenantId(1L);
        config.setId(2L);
        config.setKind(StorageKind.S3);
        config.setVersion(1);
        config.setAccessKey("test");
        config.setSecretCipher(cipher.encrypt("example"));
        config.setBucket("test-bucket");
        config.setEndpoint("http://rustfs:9000");
        config.setSignEndpoint("https://objects.example.org");
        config.setRegion("us-east-1");
        try {
            var target = new StoredObject(registry.client(config), "1/object", 6L, "upload");
            var rules = new FileConfig();
            rules.setMode(Channel.BOTH);
            var support = target.client().getFileStorageSupportInfo();
            assertEquals(Mode.DIRECT, UploadRules.select(rules, Mode.AUTO, 1, support));
            assertEquals(Mode.DIRECT_MULTIPART, UploadRules.select(rules, Mode.AUTO, UploadRules.AUTO_THRESHOLD, support));
            rules.setMode(Channel.SERVER);
            assertThrows(CommonException.class, () -> UploadRules.select(rules, Mode.DIRECT, 1, support));
            rules.setMode(Channel.DIRECT);
            assertThrows(CommonException.class, () -> UploadRules.select(rules, Mode.SERVER, 1, support));
            var limits = support.getMultipartUpload().setMaxPartCount(2);
            assertEquals(15 * UploadRules.MIB, UploadRules.partSize(null, 30 * UploadRules.MIB, limits));
            assertThrows(CommonException.class, () -> UploadRules.partSize(null, 130 * UploadRules.MIB, limits));
            assertTrue(
                    target.sign(HttpMethod.PUT, null, 300)
                            .url()
                            .startsWith("https://objects.example.org/test-bucket/1/object?"));
            String preview = target.preview("image/png", 900).url();
            assertTrue(preview.contains("response-content-type=image%2Fpng"), preview);
            assertTrue(preview.contains("response-content-disposition=inline"));
            assertTrue(target.sign(HttpMethod.PUT, 2, 300).url().contains("partNumber=2"));
            assertThrows(CommonException.class, () -> registry.validateEndpoint("http://other"));
        } finally {
            registry.close();
        }
    }

    @Test
    void storageNamesAndPrefixes() {
        assertEquals("", UploadRules.normalizePrefix(null));
        assertEquals("local/docs", UploadRules.normalizePrefix("local/docs/"));
        assertThrows(CommonException.class, () -> UploadRules.normalizePrefix("/local"));
        assertThrows(CommonException.class, () -> UploadRules.normalizePrefix("local//docs"));
        assertTrue(UploadRules.storageFilename("报告.v1.PDF").endsWith(".PDF"));
        for (var name : List.of(".env", "README", "file.", "file.a?b")) {
            assertDoesNotThrow(
                    () -> {
                        UUID.fromString(UploadRules.storageFilename(name));
                    });
        }
    }

    @Test
    void rules() {
        var config = new FileConfig();
        config.setMode(Channel.BOTH);
        config.setMaxBytes(Long.MAX_VALUE);
        config.setExtensions("pdf,jpg");
        assertThrows(CommonException.class, () -> UploadRules.validate(config, "../a.pdf", 1));
        var task = new FileTask();
        task.setFileSize(1024 * UploadRules.MIB);
        task.setPartSize(UploadRules.DEFAULT_PART);
        assertEquals(4 * UploadRules.MIB, UploadRules.expected(task, 103));
        assertThrows(CommonException.class, () -> UploadRules.expected(task, 104));
    }
}
