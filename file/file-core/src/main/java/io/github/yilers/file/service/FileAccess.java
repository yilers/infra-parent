package io.github.yilers.file.service;

import static io.github.yilers.core.constant.CommonConst.YES;

import cn.dev33.satoken.stp.StpUtil;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;

import io.github.yilers.file.entity.*;
import io.github.yilers.file.mapper.*;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.exception.CommonException;

import lombok.RequiredArgsConstructor;

import org.springframework.stereotype.Component;

import java.util.Objects;

/** 所有入口共享的租户、资源归属和配置授权边界。机器凭证不能继承管理员身份。 */
@Component
@RequiredArgsConstructor
public class FileAccess {
    private final FileConfigMapper fileConfigMapper;
    private final FilePlatformConfigMapper filePlatformConfigMapper;
    private final FileConfigGrantMapper fileConfigGrantMapper;

    public static void require(boolean ok, String message) {
        if (!ok) throw new CommonException(message);
    }

    public static Long tenant() {
        Long id = RequestContextHolder.getTenantId();
        require(id != null && (user() != null ^ credential() != null), "缺少文件调用身份");
        return id;
    }

    public static Long user() {
        return RequestContextHolder.getUserId();
    }

    public static Long credential() {
        return RequestContextHolder.getCredentialId();
    }

    public static void owner(Long userId, Long credentialId, String managePermission) {
        tenant();
        boolean mine = Objects.equals(userId, user()) && Objects.equals(credentialId, credential());
        require(
                mine
                        || (user() != null
                                && managePermission != null
                                && StpUtil.hasPermission(managePermission)),
                "无权访问该文件或任务");
    }

    public FileConfig resolve(String code) {
        tenant();
        var query = Wrappers.<FileConfig>lambdaQuery();
        if (code == null || code.isBlank())
            query.eq(FileConfig::getIsDefault, YES).eq(FileConfig::getUsable, YES);
        else query.eq(FileConfig::getCode, code);
        return authorize(fileConfigMapper.selectOne(query));
    }

    public FileConfig config(Long id) {
        tenant();
        return authorize(fileConfigMapper.selectById(id));
    }

    private FileConfig authorize(FileConfig config) {
        require(config != null && YES.equals(config.getUsable()), "文件配置不存在或已停用");
        if (credential() != null)
            require(
                    fileConfigGrantMapper.exists(
                            Wrappers.<FileConfigGrant>lambdaQuery()
                                    .eq(FileConfigGrant::getConfigId, config.getId())
                                    .eq(FileConfigGrant::getCredentialId, credential())),
                    "凭证未授权该文件配置");
        return config;
    }

    public FilePlatformConfig platform(Long id) {
        var platform = usablePlatform(id);
        require(platform != null, "存储平台不可用");
        return platform;
    }

    /** 匿名读取时不向外区分平台不存在和已停用。 */
    FilePlatformConfig usablePlatform(Long id) {
        var platform = filePlatformConfigMapper.selectById(id);
        return platform != null && YES.equals(platform.getUsable()) ? platform : null;
    }
}
