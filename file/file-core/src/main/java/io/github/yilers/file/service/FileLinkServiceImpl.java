package io.github.yilers.file.service;

import static io.github.yilers.core.constant.CommonConst.YES;
import static io.github.yilers.file.service.FileAccess.require;

import io.github.yilers.file.entity.*;
import io.github.yilers.file.mapper.*;
import io.github.yilers.file.model.*;
import io.github.yilers.file.storage.*;
import io.github.yilers.web.context.RequestContextHolder;

import lombok.RequiredArgsConstructor;

import org.springframework.beans.BeanUtils;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.http.HttpMethod;
import org.springframework.stereotype.Service;
import org.springframework.web.util.UriUtils;

import java.nio.charset.StandardCharsets;
import java.time.*;
import java.util.*;

/** 分享只签发读取能力。私有链接在有效期内可多次读取，支持媒体拖动和断点下载。 */
@Service
@RequiredArgsConstructor
public class FileLinkServiceImpl implements FileLinkService {
    private static final String KEY_PREFIX = "file:read:";
    private static final Set<Integer> SHARE_SECONDS = Set.of(900, 3600, 43200, 86400);
    private final FileService fileService;
    private final FileAccess fileAccess;
    private final FileStorageMapper fileStorageMapper;
    private final FileInfoMapper fileInfoMapper;
    private final FileConfigMapper fileConfigMapper;
    private final StorageRegistry registry;
    private final ObjectProvider<StringRedisTemplate> redis;
    private final ObjectProvider<FileUserProvider> userProvider;
    private final ObjectProvider<FileTenantProvider> tenantProvider;

    private FileStorage storage(FileInfo info) {
        var storage = fileStorageMapper.selectById(info.getStorageId());
        require(storage != null, "物理文件不存在");
        return storage;
    }

    @Override
    public FileView detail(Long id, boolean includeLocation) {
        var info = fileService.findById(id);
        var storage = storage(info);
        var platform = fileAccess.platform(storage.getPlatformId());
        var view = new FileView();
        BeanUtils.copyProperties(info, view);
        view.setPlatformId(platform.getId());
        view.setPlatformName(platform.getName());
        view.setAccessMode(platform.getAccessMode());
        if (includeLocation) {
            view.setBucket(platform.getBucket());
            view.setObjectKey(storage.getObjectKey());
        }
        if (info.getCreateId() != null)
            userProvider.ifAvailable(
                    provider -> view.setUploader(provider.displayName(info.getCreateId())));
        return view;
    }

    @Override
    public FileLink preview(Long id) {
        var info = fileService.findById(id);
        require(FileCategory.of(info.getFileName()) != FileCategory.OTHER, "此文件类型不支持预览");
        return link(info, null, true);
    }

    @Override
    public FileLink share(Long id, Integer seconds) {
        return link(fileService.findById(id), seconds, false);
    }

    private FileLink link(FileInfo info, Integer seconds, boolean preview) {
        var storage = storage(info);
        var platform = fileAccess.platform(storage.getPlatformId());
        String type = FileCategory.contentType(info.getFileName());
        // 预览始终使用短期票据，只有显式分享才生成长期地址，避免预览绕过分享权限。
        if (!preview
                && platform.getKind() == StorageKind.LOCAL
                && platform.getAccessMode() == FileAccessMode.PUBLIC) {
            var tenants = tenantProvider.getIfAvailable();
            require(tenants != null && tenants.isUsable(info.getTenantId()), "未配置租户校验或租户不可用");
            String code = fileInfoMapper.publicCode(info.getId());
            if (code == null) {
                String candidate = UUID.randomUUID().toString();
                code =
                        fileInfoMapper.assignPublicCode(info.getId(), candidate) == 1
                                ? candidate
                                : fileInfoMapper.publicCode(info.getId());
            }
            require(code != null, "文件不存在");
            return new FileLink(
                    info.getId(), info.getFileName(), type, "/public/file/access/" + code, null);
        }
        // 公开分享复用浏览器可达端点。预览仍使用签名覆盖响应类型，避免旧文件触发下载。
        if (!preview
                && platform.getKind() == StorageKind.S3
                && platform.getAccessMode() == FileAccessMode.PUBLIC) {
            String endpoint = platform.getSignEndpoint();
            if (endpoint == null || endpoint.isBlank()) endpoint = platform.getEndpoint();
            registry.validateEndpoint(endpoint);
            // 历史对象键可能包含连续斜杠，不能让 URI 构造器折叠路径。
            String url =
                    endpoint
                            + "/"
                            + UriUtils.encodePathSegment(
                                    platform.getBucket(), StandardCharsets.UTF_8)
                            + "/"
                            + UriUtils.encodePath(storage.getObjectKey(), StandardCharsets.UTF_8);
            return new FileLink(info.getId(), info.getFileName(), type, url, null);
        }
        if (preview) seconds = fileAccess.config(info.getConfigId()).getTtlSeconds();
        else require(seconds != null && SHARE_SECONDS.contains(seconds), "不支持的分享时长");
        if (platform.getKind() == StorageKind.S3) {
            var object = object(platform, storage);
            var signed =
                    type == null
                            ? object.sign(HttpMethod.GET, null, seconds)
                            : object.preview(type, seconds);
            return new FileLink(
                    info.getId(), info.getFileName(), type, signed.url(), signed.expiresAt());
        }
        String ticket = UUID.randomUUID().toString();
        // 只存租户及文件标识，匿名请求不能传入对象路径或切换租户。
        redis.getObject()
                .opsForValue()
                .set(
                        KEY_PREFIX + ticket,
                        info.getTenantId() + ":" + info.getId(),
                        Duration.ofSeconds(seconds));
        return new FileLink(
                info.getId(),
                info.getFileName(),
                type,
                "/public/file/" + ticket,
                LocalDateTime.now().plusSeconds(seconds));
    }

    private StoredObject object(FilePlatformConfig platform, FileStorage storage) {
        return new StoredObject(
                registry.client(platform), storage.getObjectKey(), storage.getFileSize(), null);
    }

    @Override
    public LocalFile resolve(String ticket) {
        if (ticket == null || !ticket.matches("[a-f0-9-]{36}")) return null;
        String value = redis.getObject().opsForValue().get(KEY_PREFIX + ticket);
        if (value == null) return null;
        String[] ids = value.split(":");
        return resolveLocal(Long.valueOf(ids[0]), Long.valueOf(ids[1]), false);
    }

    @Override
    public LocalFile resolvePublic(String publicCode) {
        if (publicCode == null || !publicCode.matches("[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}"))
            return null;
        var target = fileInfoMapper.locatePublicFile(publicCode);
        if (target == null) return null;
        return resolveLocal(target.getTenantId(), target.getId(), true);
    }

    private LocalFile resolveLocal(Long tenantId, Long fileId, boolean publicLink) {
        var previous = RequestContextHolder.getContext();
        RequestContextHolder.clear();
        try {
            RequestContextHolder.setTenantId(tenantId);
            var tenants = tenantProvider.getIfAvailable();
            // 未接入租户校验的独立宿主仍可使用临时票据，公开链接默认拒绝。
            if (tenants == null ? publicLink : !tenants.isUsable(tenantId)) return null;
            var info = fileInfoMapper.selectById(fileId);
            if (info == null || !tenantId.equals(info.getTenantId())) return null;
            var config = fileConfigMapper.selectById(info.getConfigId());
            if (config == null || !YES.equals(config.getUsable())) return null;
            var storage = fileStorageMapper.selectById(info.getStorageId());
            if (storage == null) return null;
            var platform = fileAccess.usablePlatform(storage.getPlatformId());
            if (platform == null || platform.getKind() != StorageKind.LOCAL) return null;
            if (publicLink && platform.getAccessMode() != FileAccessMode.PUBLIC) return null;
            return new LocalFile(info, object(platform, storage)::read);
        } finally {
            RequestContextHolder.clear();
            if (previous != null) RequestContextHolder.setContext(previous);
        }
    }
}
