package io.github.yilers.file.service;

import io.github.yilers.file.entity.FileConfig;
import io.github.yilers.file.entity.FilePlatformConfig;

import java.util.List;

/** 租户的存储平台、上传规则及外部凭证授权。 */
public interface FileSettingsService {
    Long savePlatform(FilePlatformConfig input, String secret);

    Long saveConfig(FileConfig input);

    void deletePlatform(Long id);

    void deleteConfig(Long id);

    void grant(Long id, List<Long> credentialIds);
}
