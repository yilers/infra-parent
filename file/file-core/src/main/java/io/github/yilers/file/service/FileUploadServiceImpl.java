package io.github.yilers.file.service;

import static io.github.yilers.core.constant.CommonConst.YES;
import static io.github.yilers.file.model.Upload.Status.*;
import static io.github.yilers.file.service.FileAccess.*;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;

import io.github.yilers.file.entity.*;
import io.github.yilers.file.mapper.*;
import io.github.yilers.file.model.FileCategory;
import io.github.yilers.file.model.Upload;
import io.github.yilers.file.model.Upload.*;
import io.github.yilers.file.storage.*;
import io.github.yilers.x.file.storage.core.upload.FilePartInfo;

import lombok.RequiredArgsConstructor;

import org.springframework.http.HttpMethod;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.InputStream;
import java.security.DigestInputStream;
import java.time.LocalDateTime;
import java.util.*;

/** 普通上传直接生成文件。仅跨请求的预签名及分片上传持久化任务。 */
@Service
@RequiredArgsConstructor
@Transactional(rollbackFor = Exception.class)
public class FileUploadServiceImpl implements FileUploadService {
    private final FileAccess fileAccess;
    private final StorageRegistry registry;
    private final FileInfoMapper fileInfoMapper;
    private final FileStorageMapper fileStorageMapper;
    private final FileTaskMapper fileTaskMapper;
    private final FilePartMapper filePartMapper;

    /** 仅写入允许浏览器预览的媒体类型，未识别的文件保持二进制下载。 */
    private static String contentType(String name) {
        return Objects.requireNonNullElse(
                FileCategory.contentType(name), "application/octet-stream");
    }

    private static String key(FileConfig config, String fileName) {
        String prefix = UploadRules.normalizePrefix(config.getPrefix());
        return tenant()
                + "/"
                + config.getId()
                + "/"
                + (prefix.isEmpty() ? "" : prefix + "/")
                + UploadRules.storageFilename(fileName);
    }

    private StoredObject object(FileTask task) {
        return new StoredObject(
                registry.client(fileAccess.platform(task.getPlatformId())),
                task.getObjectKey(),
                task.getFileSize(),
                task.getUploadId());
    }

    /** 外部调用以凭证和 requestId 幂等，重试不得复用其它文件的请求编号。 */
    private FileInfo previous(
            FileConfig config, String requestId, String name, long size, String sha) {
        if (credential() == null) return null;
        require(
                requestId != null && requestId.matches("[A-Za-z0-9_-]{1,64}"),
                "外部上传必须提供有效 requestId");
        var existing =
                fileInfoMapper.selectOne(
                        Wrappers.<FileInfo>lambdaQuery()
                                .eq(FileInfo::getCredentialId, credential())
                                .eq(FileInfo::getRequestId, requestId));
        if (existing != null)
            require(
                    existing.getConfigId().equals(config.getId())
                            && existing.getFileSize() == size
                            && existing.getFileName().equals(name)
                            && (sha == null || sha.equals(existing.getSha256())),
                    "请求标识已用于其他文件");
        return existing;
    }

    @Override
    public Plan init(Init input) {
        var config = fileAccess.resolve(input.configCode());
        UploadRules.validate(config, input.fileName(), input.size());
        require(input.sha256() != null && input.sha256().matches("[0-9a-f]{64}"), "需要文件 SHA-256");
        var platform = fileAccess.platform(config.getPlatformId());
        var support = registry.client(platform).getFileStorageSupportInfo();
        Mode mode = UploadRules.select(config, input.mode(), input.size(), support);
        var previous =
                previous(config, input.requestId(), input.fileName(), input.size(), input.sha256());
        if (previous != null) return new Plan(mode, null, null, List.of(), previous);
        // 秒传仅复用同一主体、同一配置的已验证文件，避免凭摘要获取其他用户的数据。
        if (YES.equals(config.getInstant()) && !input.skipInstant()) {
            var match =
                    fileInfoMapper
                            .selectPage(
                                    new Page<FileInfo>(1, 1, false),
                                    Wrappers.<FileInfo>lambdaQuery()
                                            .eq(FileInfo::getConfigId, config.getId())
                                            .eq(FileInfo::getSha256, input.sha256())
                                            .eq(FileInfo::getFileSize, input.size())
                                            .eq(user() != null, FileInfo::getCreateId, user())
                                            .eq(
                                                    credential() != null,
                                                    FileInfo::getCredentialId,
                                                    credential()))
                            .getRecords()
                            .stream()
                            .findFirst()
                            .orElse(null);
            if (match != null) {
                var storage = fileStorageMapper.lock(match.getStorageId());
                if (storage != null && fileInfoMapper.selectById(match.getId()) != null) {
                    return new Plan(
                            mode,
                            null,
                            null,
                            List.of(),
                            link(
                                    storage,
                                    config.getId(),
                                    input.fileName(),
                                    Upload.INSTANT,
                                    input.requestId()));
                }
            }
        }
        if (mode == Mode.SERVER) return new Plan(mode, null, null, List.of(), null);
        var query = Wrappers.<FileTask>lambdaQuery();
        if (credential() != null)
            query.eq(FileTask::getCredentialId, credential())
                    .eq(FileTask::getRequestId, input.requestId());
        else
            query.eq(FileTask::getCreateId, user())
                    .eq(FileTask::getConfigId, config.getId())
                    .eq(FileTask::getSha256, input.sha256())
                    .eq(FileTask::getMode, mode.name())
                    .eq(FileTask::getFileName, input.fileName())
                    .eq(FileTask::getStatus, UPLOADING.name())
                    .gt(FileTask::getExpireTime, LocalDateTime.now());
        var saved =
                fileTaskMapper
                        .selectPage(
                                new Page<FileTask>(1, 1, false), query.orderByDesc(FileTask::getId))
                        .getRecords()
                        .stream()
                        .findFirst()
                        .orElse(null);
        if (saved != null) {
            require(
                    saved.getConfigId().equals(config.getId())
                            && saved.getSha256().equals(input.sha256())
                            && saved.getMode().equals(mode.name())
                            && saved.getFileSize() == input.size()
                            && saved.getFileName().equals(input.fileName()),
                    "请求标识已用于其他任务");
            return progress(saved.getId());
        }
        var task = new FileTask();
        task.setTenantId(tenant());
        task.setCreateId(user());
        task.setCredentialId(credential());
        task.setRequestId(input.requestId());
        task.setConfigId(config.getId());
        task.setPlatformId(platform.getId());
        task.setObjectKey(key(config, input.fileName()));
        task.setMode(mode.name());
        task.setStatus(UPLOADING.name());
        task.setFileSize(input.size());
        task.setFileName(input.fileName());
        task.setPartSize(
                mode.multipart()
                        ? UploadRules.partSize(input.partSize(), input.size(), support.getMultipartUpload())
                        : input.size());
        task.setSha256(input.sha256());
        task.setVersion(1);
        task.setCreateTime(LocalDateTime.now());
        task.setUpdateTime(task.getCreateTime());
        task.setExpireTime(task.getCreateTime().plusDays(1));
        if (mode.multipart()) {
            var target = object(task);
            var remote =
                    target.client()
                            .initiateMultipartUpload()
                            .setPath(target.info().getPath())
                            .setSaveFilename(target.info().getFilename())
                            .setOriginalFilename(input.fileName())
                            .setSize(input.size())
                            .setContentType(contentType(input.fileName()))
                            .init();
            task.setUploadId(remote.getUploadId());
            StorageRollback.register(() -> target.client().abortMultipartUpload(remote).abort());
        }
        fileTaskMapper.insert(task);
        return new Plan(mode, task.getId(), task.getPartSize(), List.of(), null);
    }

    @Override
    public FileInfo upload(Metadata metadata, InputStream content, long size) {
        var config = fileAccess.resolve(metadata.configCode());
        UploadRules.validate(config, metadata.fileName(), size);
        require(config.getMode() == Upload.Channel.SERVER || config.getMode() == Upload.Channel.BOTH,
                "此配置不允许后端上传");
        var previous = previous(config, metadata.requestId(), metadata.fileName(), size, null);
        if (previous != null) {
            // 普通上传没有预先声明摘要，重放时仍需核对真实内容。
            var check = StoredObject.digest();
            try {
                content.transferTo(
                        new java.security.DigestOutputStream(
                                java.io.OutputStream.nullOutputStream(), check));
            } catch (java.io.IOException e) {
                throw new java.io.UncheckedIOException(e);
            }
            require(
                    previous.getSha256().equals(HexFormat.of().formatHex(check.digest())),
                    "请求标识已用于其他文件");
            return previous;
        }
        if (credential() != null)
            require(
                    !fileTaskMapper.exists(
                            Wrappers.<FileTask>lambdaQuery()
                                    .eq(FileTask::getCredentialId, credential())
                                    .eq(FileTask::getRequestId, metadata.requestId())),
                    "请求标识已用于上传任务");
        var key = key(config, metadata.fileName());
        var target =
                new StoredObject(
                        registry.client(fileAccess.platform(config.getPlatformId())),
                        key,
                        size,
                        null);
        StorageRollback.register(() -> target.client().delete(target.info()));
        var digest = StoredObject.digest();
        target.client()
                .of(
                        new DigestInputStream(content, digest),
                        metadata.fileName(),
                        contentType(metadata.fileName()),
                        size)
                .setPath(target.info().getPath())
                .setSaveFilename(target.info().getFilename())
                .upload();
        return save(
                config,
                key,
                size,
                HexFormat.of().formatHex(digest.digest()),
                metadata.fileName(),
                Mode.SERVER.name(),
                metadata.requestId());
    }

    /** 管理权限只用于取消操作，不能替其他用户签发写入地址或确认文件。 */
    private FileTask task(Long id, boolean lock, boolean manage) {
        tenant();
        require(id != null, "缺少任务ID");
        var task = lock ? fileTaskMapper.lock(id) : fileTaskMapper.selectById(id);
        require(task != null, "任务不存在");
        owner(
                task.getCreateId(),
                task.getCredentialId(),
                manage
                                && user() != null
                                && !Objects.equals(user(), task.getCreateId())
                                && cn.dev33.satoken.stp.StpUtil.hasPermission("file:task:abort")
                        ? "file:task:manage"
                        : null);
        var config = fileAccess.config(task.getConfigId());
        require(config.getPlatformId().equals(task.getPlatformId()), "任务平台已变更");
        if (!manage && UPLOADING.name().equals(task.getStatus())) {
            UploadRules.validate(config, task.getFileName(), task.getFileSize());
            UploadRules.select(
                    config,
                    Mode.valueOf(task.getMode()),
                    task.getFileSize(),
                    registry.client(fileAccess.platform(task.getPlatformId())).getFileStorageSupportInfo());
        }
        return task;
    }

    private static void active(FileTask task) {
        require(
                UPLOADING.name().equals(task.getStatus())
                        && task.getExpireTime().isAfter(LocalDateTime.now()),
                "上传任务已结束或过期");
    }

    @Override
    public List<Signed> presign(Task request) {
        var task = task(request.taskId(), false, false);
        active(task);
        var target = object(task);
        int seconds = fileAccess.config(task.getConfigId()).getTtlSeconds();
        if (Mode.DIRECT.name().equals(task.getMode()))
            return List.of(target.sign(HttpMethod.PUT, null, seconds));
        require(
                Mode.DIRECT_MULTIPART.name().equals(task.getMode())
                        && request.numbers() != null
                        && !request.numbers().isEmpty()
                        && request.numbers().size() <= UploadRules.SIGN_BATCH,
                "分片签名请求无效");
        return request.numbers().stream()
                .distinct()
                .map(
                        n -> {
                            UploadRules.expected(task, n);
                            return target.sign(HttpMethod.PUT, n, seconds);
                        })
                .toList();
    }

    @Override
    public void part(Long id, int number, InputStream content, long size) {
        // 本地存储的分片索引采用追加写。锁住本任务，避免同号重试或合并与写入冲突。
        var task = task(id, true, false);
        active(task);
        require(
                Mode.SERVER_MULTIPART.name().equals(task.getMode())
                        && size == UploadRules.expected(task, number),
                "分片模式或长度不正确");
        var target = object(task);
        var part = target.client().uploadPart(target.info(), number, content, size).upload();
        filePartMapper.delete(
                Wrappers.<FilePart>lambdaQuery()
                        .eq(FilePart::getTaskId, id)
                        .eq(FilePart::getPartNumber, number));
        recordPart(task, part);
    }

    private void recordPart(FileTask task, FilePartInfo remote) {
        var part = new FilePart();
        part.setTaskId(task.getId());
        part.setTenantId(task.getTenantId());
        part.setPartNumber(remote.getPartNumber());
        part.setPartSize(remote.getPartSize());
        part.setEtag(remote.getETag());
        filePartMapper.insert(part);
    }

    @Override
    public Plan progress(Long id) {
        var task = task(id, true, false);
        var mode = Mode.valueOf(task.getMode());
        if (COMPLETED.name().equals(task.getStatus()))
            return new Plan(
                    mode,
                    id,
                    task.getPartSize(),
                    List.of(),
                    fileInfoMapper.selectById(task.getFileId()));
        active(task);
        var numbers = new ArrayList<Integer>();
        if (mode.multipart()) {
            var parts = object(task).parts();
            var local = new HashMap<Integer, FilePart>();
            for (var part :
                    filePartMapper.selectList(
                            Wrappers.<FilePart>lambdaQuery().eq(FilePart::getTaskId, id)))
                local.put(part.getPartNumber(), part);
            for (var part : parts) {
                int n = part.getPartNumber();
                if (part.getPartSize() != UploadRules.expected(task, n)) continue;
                numbers.add(n);
                var known = local.remove(n);
                if (known != null && known.getEtag().equals(part.getETag())) continue;
                if (known != null) filePartMapper.deleteById(known.getId());
                recordPart(task, part);
            }
            for (var stale : local.values()) filePartMapper.deleteById(stale.getId());
        }
        return new Plan(mode, id, task.getPartSize(), numbers, null);
    }

    @Override
    public FileInfo complete(Long id) {
        var task = task(id, true, false);
        if (COMPLETED.name().equals(task.getStatus()))
            return fileInfoMapper.selectById(task.getFileId());
        active(task);
        var target = object(task);
        var client = target.client();
        String key = task.getObjectKey();
        if (task.getUploadId() != null) {
            // 对象已合并但上一次数据库提交失败时允许再次确认。
            if (!client.exists(target.info())) {
                var parts = target.parts();
                require(
                        parts.size() == Math.ceilDiv(task.getFileSize(), task.getPartSize()),
                        "分片不完整");
                for (int i = 0; i < parts.size(); i++) {
                    var part = parts.get(i);
                    require(
                            part.getPartNumber() == i + 1
                                    && part.getPartSize() == UploadRules.expected(task, i + 1),
                            "分片长度或顺序不正确");
                }
                client.completeMultipartUpload(target.info()).setPartInfoList(parts).complete();
            }
        } else {
            // 普通 PUT 地址有效期内可重复写入。复制至新的不可签写对象后才允许对外访问。
            require(
                    client.getFile(target.info()).getSize().equals(task.getFileSize()),
                    "直传文件大小不匹配");
            key = key(fileAccess.config(task.getConfigId()), task.getFileName());
            var destination = new StoredObject(client, key, task.getFileSize(), null);
            StorageRollback.register(() -> client.delete(destination.info()));
            client.copy(target.info())
                    .setPath(destination.info().getPath())
                    .setFilename(destination.info().getFilename())
                    .copy();
            target = destination;
        }
        require(
                client.getFile(target.info()).getSize().equals(task.getFileSize())
                        && task.getSha256().equals(target.checksum()),
                "文件大小或摘要不匹配，请取消并重新上传");
        var result =
                save(
                        fileAccess.config(task.getConfigId()),
                        key,
                        task.getFileSize(),
                        task.getSha256(),
                        task.getFileName(),
                        task.getMode(),
                        task.getRequestId());
        task.setFileId(result.getId());
        finish(task, Status.COMPLETED);
        return result;
    }

    @Override
    public void abort(Long id) {
        var task = task(id, true, true);
        if (ABORTED.name().equals(task.getStatus())) return;
        require(UPLOADING.name().equals(task.getStatus()), "已完成的任务不能取消");
        cancel(task);
    }

    void cancel(FileTask task) {
        var target = object(task);
        if (target.client().exists(target.info()))
            require(target.client().delete(target.info()), "暂存对象删除失败");
        else if (task.getUploadId() != null)
            target.client().abortMultipartUpload(target.info()).abort();
        finish(task, Status.ABORTED);
    }

    private void finish(FileTask task, Status status) {
        task.setStatus(status.name());
        task.setUpdateTime(LocalDateTime.now());
        require(fileTaskMapper.updateById(task) == 1, "任务状态已变化");
        filePartMapper.delete(
                Wrappers.<FilePart>lambdaQuery().eq(FilePart::getTaskId, task.getId()));
    }

    private FileInfo save(
            FileConfig config,
            String key,
            long size,
            String hash,
            String name,
            String mode,
            String requestId) {
        var storage = new FileStorage();
        storage.setPlatformId(config.getPlatformId());
        storage.setObjectKey(key);
        storage.setFileSize(size);
        storage.setSha256(hash);
        storage.setTenantId(tenant());
        storage.setVersion(1);
        storage.setCreateId(user());
        storage.setCreateTime(LocalDateTime.now());
        storage.setUpdateTime(storage.getCreateTime());
        fileStorageMapper.insert(storage);
        return link(storage, config.getId(), name, mode, requestId);
    }

    private FileInfo link(
            FileStorage storage, Long configId, String name, String mode, String requestId) {
        var info = new FileInfo();
        info.setStorageId(storage.getId());
        info.setConfigId(configId);
        info.setFileName(name);
        info.setFileSize(storage.getFileSize());
        info.setSha256(storage.getSha256());
        info.setMode(mode);
        info.setCredentialId(credential());
        info.setRequestId(requestId);
        info.setTenantId(tenant());
        info.setCreateId(user());
        info.setVersion(1);
        info.setCreateTime(LocalDateTime.now());
        info.setUpdateTime(info.getCreateTime());
        fileInfoMapper.insert(info);
        return info;
    }
}
