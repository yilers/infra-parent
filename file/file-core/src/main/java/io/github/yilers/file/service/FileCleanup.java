package io.github.yilers.file.service;

import static io.github.yilers.file.model.Upload.Status.*;
import static io.github.yilers.file.service.FileAccess.require;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;

import io.github.yilers.file.entity.FileInfo;
import io.github.yilers.file.mapper.*;
import io.github.yilers.file.model.Upload.Mode;
import io.github.yilers.file.storage.*;
import io.github.yilers.web.context.RequestContextHolder;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.LocalDateTime;

/** 后台仅清理由本系统创建的对象，所有删除均在租户上下文内复核。 */
@Slf4j
@Component
@RequiredArgsConstructor
public class FileCleanup {
    private final FileCleanupMapper fileCleanupMapper;
    private final FileTaskMapper fileTaskMapper;
    private final FileStorageMapper fileStorageMapper;
    private final FileInfoMapper fileInfoMapper;
    private final FilePlatformConfigMapper filePlatformConfigMapper;
    private final StorageRegistry registry;
    private final FileUploadServiceImpl fileUploadService;
    private final TransactionTemplate transactionTemplate;

    @Scheduled(cron = "${file.cleanup.cron:0 */10 * * * *}")
    public void run() {
        var now = LocalDateTime.now();
        fileCleanupMapper.expired(now.minusHours(1)).forEach(c -> clean(c, true));
        fileCleanupMapper.unreferenced(now.minusHours(1)).forEach(c -> clean(c, false));
    }

    private void clean(FileCleanupMapper.Candidate candidate, boolean task) {
        var previous = RequestContextHolder.getContext();
        RequestContextHolder.clear();
        try {
            RequestContextHolder.setTenantId(candidate.tenantId());
            transactionTemplate.executeWithoutResult(
                    tx -> {
                        if (task) expire(candidate.id());
                        else remove(candidate.id());
                    });
        } catch (RuntimeException ex) {
            log.warn("文件清理失败，稍后重试 id={} type={}", candidate.id(), ex.getClass().getSimpleName());
        } finally {
            RequestContextHolder.clear();
            if (previous != null) RequestContextHolder.setContext(previous);
        }
    }

    private void expire(Long id) {
        var task = fileTaskMapper.lock(id);
        if (task == null || task.getExpireTime().isAfter(LocalDateTime.now().minusHours(1))) return;
        if (UPLOADING.name().equals(task.getStatus())) fileUploadService.cancel(task);
        // 已完成的单次 PUT 使用独立暂存键，等最后一份写签名失效后再次清理。
        if (Mode.DIRECT.name().equals(task.getMode())) {
            deleteObject(task.getPlatformId(), task.getObjectKey(), task.getFileSize());
            fileTaskMapper.deleteById(id);
        }
    }

    private void remove(Long id) {
        var storage = fileStorageMapper.lock(id);
        if (storage == null
                || fileInfoMapper.exists(
                        Wrappers.<FileInfo>lambdaQuery().eq(FileInfo::getStorageId, id))) return;
        deleteObject(storage.getPlatformId(), storage.getObjectKey(), storage.getFileSize());
        fileStorageMapper.deleteById(id);
    }

    private void deleteObject(Long platformId, String key, long size) {
        var client = registry.client(filePlatformConfigMapper.selectById(platformId));
        var target = new StoredObject(client, key, size, null);
        require(!client.exists(target.info()) || client.delete(target.info()), "清理对象失败");
    }
}
