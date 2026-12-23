package io.github.yilers.file.storage;

import static io.github.yilers.file.service.FileAccess.require;

import io.github.yilers.file.entity.FilePlatformConfig;
import io.github.yilers.file.model.StorageKind;
import io.github.yilers.x.file.storage.core.*;
import io.github.yilers.x.file.storage.core.platform.AmazonS3V2FileStorage;

import jakarta.annotation.PreDestroy;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import software.amazon.awssdk.core.checksums.RequestChecksumCalculation;

import java.io.IOException;
import java.net.URI;
import java.nio.file.*;
import java.util.*;

/** 按租户和平台版本隔离 SDK 客户端。管理端只能选择运维允许的端点，不能指定本地绝对路径。 */
@Component
public class StorageRegistry {
    private final Path root;
    private final Set<String> allowed;
    private final StorageSecretCipher cipher;
    private final Map<String, Client> clients = new HashMap<>();

    private record Client(int version, FileStorageService service) {}

    public StorageRegistry(
            @Value("${file.root:./data/files}") String root,
            @Value("${file.allowed-endpoints:}") String endpoints,
            StorageSecretCipher cipher) {
        this.root = Path.of(root).toAbsolutePath().normalize();
        this.allowed = new HashSet<>(Arrays.asList(endpoints.split(",")));
        this.cipher = cipher;
    }

    public void validateEndpoint(String address) {
        require(address != null && allowed.contains(address), "请先在 file.allowed-endpoints 中配置存储端点");
        URI uri = URI.create(address);
        require(
                uri.getHost() != null
                        && uri.getRawUserInfo() == null
                        && uri.getQuery() == null
                        && uri.getFragment() == null
                        && Set.of("http", "https").contains(uri.getScheme())
                        && uri.getPath().isEmpty(),
                "存储端点应仅包含协议、主机和可选端口");
    }

    public synchronized FileStorageService client(FilePlatformConfig platform) {
        String key = platform.getTenantId() + "-" + platform.getId();
        Client cached = clients.get(key);
        if (cached != null && cached.version() >= platform.getVersion()) return cached.service();
        var props = new FileStorageProperties().setDefaultPlatform(key);
        if (platform.getKind() == StorageKind.LOCAL) {
            var local = new FileStorageProperties.LocalPlusConfig();
            local.setPlatform(key);
            local.setStoragePath(root.resolve(key) + "/");
            props.setLocalPlus(List.of(local));
        } else {
            require(platform.getKind() == StorageKind.S3, "未知存储平台");
            validateEndpoint(platform.getEndpoint());
            var s3 = new FileStorageProperties.AmazonS3V2Config();
            s3.setPlatform(key);
            s3.setEndPoint(platform.getEndpoint())
                    .setRegion(platform.getRegion())
                    .setPathStyleAccess(true)
                    .setBucketName(platform.getBucket())
                    .setAccessKey(platform.getAccessKey())
                    .setSecretKey(cipher.decrypt(platform.getSecretCipher()))
                    .setRequestChecksumCalculation(RequestChecksumCalculation.WHEN_REQUIRED.name());
            if (platform.getSignEndpoint() != null && !platform.getSignEndpoint().isBlank()) {
                validateEndpoint(platform.getSignEndpoint());
                s3.setPresignedEndPoint(platform.getSignEndpoint());
            }
            props.setAmazonS3V2(List.of(s3));
        }
        var service = FileStorageServiceBuilder.create(props).useDefault().build();
        clients.put(key, new Client(platform.getVersion(), service));
        if (cached != null) cached.service().destroy();
        return service;
    }

    /** 检查本地路径写权限或 S3 桶的访问权限，不生成业务文件。 */
    public void test(FilePlatformConfig config) throws IOException {
        var client = client(config);
        if (client.getFileStorage() instanceof AmazonS3V2FileStorage s3) {
            s3.getClient().getClient().headBucket(b -> b.bucket(config.getBucket()));
        } else {
            Path dir =
                    Files.createDirectories(
                            root.resolve(client.getProperties().getDefaultPlatform()));
            Files.delete(Files.createTempFile(dir, "check-", ".tmp"));
        }
    }

    @PreDestroy
    public synchronized void close() {
        clients.values().forEach(c -> c.service().destroy());
        clients.clear();
    }
}
