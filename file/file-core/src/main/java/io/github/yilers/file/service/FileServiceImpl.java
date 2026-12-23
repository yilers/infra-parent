package io.github.yilers.file.service;

import static io.github.yilers.file.service.FileAccess.*;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;

import io.github.yilers.file.entity.*;
import io.github.yilers.file.mapper.*;
import io.github.yilers.file.model.Upload.Signed;
import io.github.yilers.file.storage.*;

import lombok.RequiredArgsConstructor;

import org.springframework.http.HttpMethod;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.*;
import java.time.LocalDateTime;
import java.util.*;

/** 业务方只保存逻辑文件 ID。多个文件共享对象时，删除单个引用不会影响其它文件。 */
@Service
@RequiredArgsConstructor
public class FileServiceImpl implements FileService {
    private final FileInfoMapper fileInfoMapper;
    private final FileStorageMapper fileStorageMapper;
    private final FileAccess fileAccess;
    private final StorageRegistry registry;

    @Override
    public FileInfo findById(Long id) {
        tenant();
        var info = fileInfoMapper.selectById(id);
        require(info != null, "文件不存在");
        owner(info.getCreateId(), info.getCredentialId(), "file:list:manage");
        fileAccess.config(info.getConfigId());
        return info;
    }

    private StoredObject object(FileInfo info) {
        var storage = fileStorageMapper.selectById(info.getStorageId());
        require(storage != null, "物理文件不存在");
        return new StoredObject(
                registry.client(fileAccess.platform(storage.getPlatformId())),
                storage.getObjectKey(),
                info.getFileSize(),
                null);
    }

    @Override
    public Signed presign(Long id) {
        var info = findById(id);
        var target = object(info);
        require(
                Boolean.TRUE.equals(
                        target.client().getPresignedUrlSupportInfo().getIsSupportDownload()),
                "该平台不支持临时链接");
        return target.sign(
                HttpMethod.GET, null, fileAccess.config(info.getConfigId()).getTtlSeconds());
    }

    @Override
    public void download(Long id, OutputStream output, long offset, long length) {
        var info = findById(id);
        require(offset >= 0 && length > 0 && length <= info.getFileSize() - offset, "下载范围不正确");
        var target = object(info);
        target.client()
                .download(target.info())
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

    private static String extension(String name) {
        int dot = name.lastIndexOf('.');
        return dot < 0 ? "" : name.substring(dot);
    }

    @Override
    public void rename(Long id, String name) {
        var info = findById(id);
        UploadRules.validate(fileAccess.config(info.getConfigId()), name, info.getFileSize());
        require(extension(info.getFileName()).equalsIgnoreCase(extension(name)), "不允许修改文件类型");
        info.setFileName(name);
        info.setUpdateTime(LocalDateTime.now());
        require(fileInfoMapper.updateById(info) == 1, "文件已变更");
    }

    @Override
    @Transactional
    public void deleteById(Long id) {
        var info = findById(id);
        fileStorageMapper.lock(info.getStorageId());
        // 提交后由清理任务再次检查引用，避免数据库回滚后对象已经丢失。
        require(fileInfoMapper.deleteById(id) == 1, "文件已变更");
    }

    @Override
    public List<FileInfo> findByIds(List<Long> ids) {
        tenant();
        require(ids != null && !ids.isEmpty() && ids.size() <= 100, "文件编号列表无效");
        var byId = new HashMap<Long, FileInfo>();
        var configs = new HashSet<Long>();
        for (var info : fileInfoMapper.selectByIds(ids)) {
            owner(info.getCreateId(), info.getCredentialId(), "file:list:manage");
            if (configs.add(info.getConfigId())) fileAccess.config(info.getConfigId());
            byId.put(info.getId(), info);
        }
        require(byId.keySet().containsAll(ids), "文件不存在");
        return ids.stream().map(byId::get).toList();
    }

    @Override
    @Transactional
    public void deleteByIds(List<Long> ids) {
        var files = findByIds(ids);
        files.stream()
                .map(FileInfo::getStorageId)
                .distinct()
                .sorted()
                .forEach(fileStorageMapper::lock);
        var distinct = files.stream().map(FileInfo::getId).distinct().toList();
        require(
                fileInfoMapper.delete(
                                Wrappers.<FileInfo>lambdaQuery().in(FileInfo::getId, distinct))
                        == distinct.size(),
                "文件已变更");
    }
}
