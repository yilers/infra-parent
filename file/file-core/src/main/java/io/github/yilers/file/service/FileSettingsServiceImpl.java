package io.github.yilers.file.service;

import static io.github.yilers.core.constant.CommonConst.*;
import static io.github.yilers.file.service.FileAccess.*;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;

import io.github.yilers.auth.api.ApiCredentialProvider;
import io.github.yilers.file.entity.*;
import io.github.yilers.file.mapper.*;
import io.github.yilers.file.model.FileAccessMode;
import io.github.yilers.file.model.StorageKind;
import io.github.yilers.file.model.Upload.Channel;
import io.github.yilers.file.model.Upload.Mode;
import io.github.yilers.file.model.Upload.Status;
import io.github.yilers.file.storage.*;

import lombok.RequiredArgsConstructor;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.*;

/** 存储位置创建后固定，避免修改配置导致历史文件指向另一个桶。 */
@Service
@Transactional
@RequiredArgsConstructor
public class FileSettingsServiceImpl implements FileSettingsService {
    private final FileConfigMapper fileConfigMapper;
    private final FilePlatformConfigMapper filePlatformConfigMapper;
    private final FileStorageMapper fileStorageMapper;
    private final FileConfigGrantMapper fileConfigGrantMapper;
    private final FileTaskMapper fileTaskMapper;
    private final FileInfoMapper fileInfoMapper;
    private final StorageRegistry registry;
    private final StorageSecretCipher cipher;
    private final ObjectProvider<ApiCredentialProvider> credentialProvider;

    private static boolean text(String value) {
        return value != null && !value.isBlank();
    }

    private static boolean flag(Integer value) {
        return YES.equals(value) || NO.equals(value);
    }

    private static void validate(String name, Integer usable) {
        tenant();
        require(user() != null && text(name) && name.length() <= 80 && flag(usable), "名称或启用状态不正确");
    }

    @Override
    public Long savePlatform(FilePlatformConfig input, String secret) {
        validate(input.getName(), input.getUsable());
        var row = new FilePlatformConfig();
        row.setName(input.getName());
        row.setUsable(input.getUsable());
        row.setKind(input.getKind());
        row.setUpdateTime(LocalDateTime.now());
        var old = input.getId() == null ? null : filePlatformConfigMapper.selectById(input.getId());
        if (input.getId() != null)
            require(
                    old != null
                            && old.getVersion().equals(input.getVersion())
                            && old.getKind() == input.getKind(),
                    "平台已变更或类型不可修改");
        require(input.getKind() != null, "未知存储平台");
        // 兼容旧客户端，编辑时未提交访问方式则沿用原值。
        var accessMode = input.getAccessMode();
        if (accessMode == null && old != null) accessMode = old.getAccessMode();
        row.setAccessMode(Objects.requireNonNullElse(accessMode, FileAccessMode.PRIVATE));
        require(
                input.getKind() == StorageKind.S3 || row.getAccessMode() == FileAccessMode.PRIVATE,
                "本地存储仅支持私有访问");
        if (input.getKind() == StorageKind.S3) {
            registry.validateEndpoint(input.getEndpoint());
            if (text(input.getSignEndpoint())) registry.validateEndpoint(input.getSignEndpoint());
            require(
                    text(input.getAccessKey())
                            && text(input.getRegion())
                            && text(input.getBucket()),
                    "请填写区域、存储桶和访问标识");
            require(
                    old == null
                            || (old.getBucket().equals(input.getBucket())
                                    && old.getEndpoint().equals(input.getEndpoint())
                                    && old.getRegion().equals(input.getRegion())),
                    "不可修改平台存储位置");
            require(
                    old == null || text(secret) || old.getAccessKey().equals(input.getAccessKey()),
                    "修改访问标识时请重新填写密钥");
            row.setAccessKey(input.getAccessKey());
            row.setBucket(input.getBucket());
            row.setEndpoint(input.getEndpoint());
            row.setSignEndpoint(Objects.toString(input.getSignEndpoint(), ""));
            row.setRegion(input.getRegion());
            require(text(secret) || old != null, "请填写存储密钥");
            row.setSecretCipher(text(secret) ? cipher.encrypt(secret) : old.getSecretCipher());
        }
        if (old == null) {
            row.setTenantId(tenant());
            row.setCreateId(user());
            row.setVersion(1);
            row.setCreateTime(row.getUpdateTime());
            filePlatformConfigMapper.insert(row);
        } else {
            row.setId(old.getId());
            row.setVersion(old.getVersion());
            require(filePlatformConfigMapper.updateById(row) == 1, "平台已变更");
        }
        return row.getId();
    }

    @Override
    public Long saveConfig(FileConfig row) {
        validate(row.getName(), row.getUsable());
        require(text(row.getCode()) && row.getCode().matches("[a-zA-Z0-9_-]{1,64}"), "配置编码不正确");
        require(
                row.getMaxBytes() != null
                        && row.getMaxBytes() > 0
                        && row.getMaxBytes() <= UploadRules.MAX_FILE_SIZE,
                "文件大小上限不正确");
        require(
                row.getTtlSeconds() != null
                        && row.getTtlSeconds() >= 60
                        && row.getTtlSeconds() <= 3600,
                "签名有效期应为60至3600秒");
        require(
                flag(row.getInstant()) && flag(row.getIsDefault()) && row.getMode() != null,
                "上传规则不正确");
        row.setPrefix(UploadRules.normalizePrefix(row.getPrefix()));
        require(
                text(row.getExtensions())
                        && ("*".equals(row.getExtensions())
                                || row.getExtensions().matches("[a-zA-Z0-9]+(,[a-zA-Z0-9]+)*")),
                "扩展名请使用英文逗号分隔");
        var platform = filePlatformConfigMapper.selectById(row.getPlatformId());
        require(
                platform != null
                        && (platform.getKind().supportsPresign()
                                || row.getMode() == Channel.SERVER),
                "本地存储仅支持后端上传");
        row.setTenantId(tenant());
        row.setDeleted(NO);
        row.setUpdateTime(LocalDateTime.now());
        if (NO.equals(row.getUsable())) row.setIsDefault(NO);
        if (YES.equals(row.getIsDefault())) {
            fileConfigMapper.update(
                    Wrappers.<FileConfig>lambdaUpdate()
                            .eq(FileConfig::getIsDefault, YES)
                            .ne(row.getId() != null, FileConfig::getId, row.getId())
                            .set(FileConfig::getIsDefault, NO)
                            .setIncrBy(FileConfig::getVersion, 1));
        }
        if (row.getId() == null) {
            row.setVersion(1);
            row.setCreateId(user());
            row.setCreateTime(row.getUpdateTime());
            fileConfigMapper.insert(row);
        } else {
            var old = fileConfigMapper.selectById(row.getId());
            require(
                    old != null
                            && old.getVersion().equals(row.getVersion())
                            && old.getPlatformId().equals(row.getPlatformId())
                            && old.getCode().equals(row.getCode()),
                    "配置已变更或编码、平台不可修改");
            row.setCreateId(old.getCreateId());
            row.setCreateTime(old.getCreateTime());
            require(fileConfigMapper.updateById(row) == 1, "配置已变更");
        }
        return row.getId();
    }

    @Override
    public void deletePlatform(Long id) {
        tenant();
        require(
                !fileConfigMapper.exists(
                                Wrappers.<FileConfig>lambdaQuery()
                                        .eq(FileConfig::getPlatformId, id))
                        && !fileStorageMapper.exists(
                                Wrappers.<FileStorage>lambdaQuery()
                                        .eq(FileStorage::getPlatformId, id))
                        && !fileTaskMapper.exists(
                                Wrappers.<FileTask>lambdaQuery()
                                        .eq(FileTask::getPlatformId, id)
                                        .eq(FileTask::getMode, Mode.DIRECT.name())),
                "平台仍有关联配置、物理文件或待清理的直传任务");
        require(filePlatformConfigMapper.deleteById(id) == 1, "平台不存在");
    }

    @Override
    public void deleteConfig(Long id) {
        tenant();
        require(
                !fileInfoMapper.exists(
                                Wrappers.<FileInfo>lambdaQuery().eq(FileInfo::getConfigId, id))
                        && !fileTaskMapper.exists(
                                Wrappers.<FileTask>lambdaQuery()
                                        .eq(FileTask::getConfigId, id)
                                        .eq(FileTask::getStatus, Status.UPLOADING.name())),
                "请先清理关联文件及上传任务");
        fileConfigGrantMapper.delete(
                Wrappers.<FileConfigGrant>lambdaQuery().eq(FileConfigGrant::getConfigId, id));
        require(fileConfigMapper.deleteById(id) == 1, "配置不存在");
    }

    @Override
    public void grant(Long id, List<Long> ids) {
        tenant();
        require(
                ids != null && ids.size() <= 200 && fileConfigMapper.selectById(id) != null,
                "授权参数错误");
        fileConfigGrantMapper.delete(
                Wrappers.<FileConfigGrant>lambdaQuery().eq(FileConfigGrant::getConfigId, id));
        for (Long credentialId : new HashSet<>(ids)) {
            require(
                    credentialId != null
                            && credentialProvider
                                    .getObject()
                                    .belongsToTenant(credentialId, tenant()),
                    "无效的调用凭证");
            var grant = new FileConfigGrant();
            grant.setConfigId(id);
            grant.setTenantId(tenant());
            grant.setCredentialId(credentialId);
            fileConfigGrantMapper.insert(grant);
        }
    }
}
