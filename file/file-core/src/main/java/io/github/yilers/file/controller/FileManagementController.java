package io.github.yilers.file.controller;

import static io.github.yilers.core.constant.CommonConst.YES;
import static io.github.yilers.file.service.FileAccess.*;

import cn.dev33.satoken.annotation.*;
import cn.dev33.satoken.stp.StpUtil;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;

import io.github.yilers.core.util.Result;
import io.github.yilers.file.entity.*;
import io.github.yilers.file.mapper.*;
import io.github.yilers.file.model.FileCategory;
import io.github.yilers.file.model.FileView;
import io.github.yilers.file.model.Upload.Channel;
import io.github.yilers.file.service.*;
import io.github.yilers.file.storage.StorageRegistry;
import io.swagger.v3.oas.annotations.tags.Tag;

import lombok.RequiredArgsConstructor;

import org.springframework.web.bind.annotation.*;

import java.io.IOException;
import java.util.*;
import java.util.stream.Collectors;

/** 管理端配置和分页查询。普通上传者只能看到可选配置，不返回平台连接信息。 */
@org.springframework.boot.autoconfigure.condition.ConditionalOnProperty(
        name = "file.http.enabled",
        matchIfMissing = true)
@RestController
@RequiredArgsConstructor
@RequestMapping("/file")
@Tag(name = "文件管理")
public class FileManagementController {
    private final FileSettingsService fileSettingsService;
    private final FileConfigMapper fileConfigMapper;
    private final FileConfigGrantMapper fileConfigGrantMapper;
    private final FilePlatformConfigMapper filePlatformConfigMapper;
    private final FileInfoMapper fileInfoMapper;
    private final FileTaskMapper fileTaskMapper;
    private final StorageRegistry registry;
    private final FileAccess fileAccess;

    public record Platform(FilePlatformConfig platform, String secret) {}

    public record Grant(Long id, List<Long> credentialIds) {}

    public record Option(
            String code,
            String name,
            Integer isDefault,
            Channel mode,
            Long maxBytes,
            String extensions) {}

    @GetMapping("/platform/list")
    @SaCheckPermission(
            value = {"file:platform:list", "file:config:edit"},
            mode = SaMode.OR)
    public Result<List<FilePlatformConfig>> platforms() {
        tenant();
        return Result.ok(
                filePlatformConfigMapper.selectList(
                        Wrappers.<FilePlatformConfig>lambdaQuery()
                                .orderByDesc(FilePlatformConfig::getId)));
    }

    @PostMapping("/platform/save")
    @SaCheckPermission("file:platform:edit")
    public Result<Long> platform(@RequestBody Platform body) {
        return Result.ok(fileSettingsService.savePlatform(body.platform(), body.secret()));
    }

    @PostMapping("/platform/test/{id}")
    @SaCheckPermission("file:platform:edit")
    public Result<Void> test(@PathVariable Long id) throws IOException {
        tenant();
        registry.test(fileAccess.platform(id));
        return Result.ok();
    }

    @PostMapping("/platform/deleteById/{id}")
    @SaCheckPermission("file:platform:delete")
    public Result<Void> deletePlatform(@PathVariable Long id) {
        fileSettingsService.deletePlatform(id);
        return Result.ok();
    }

    @GetMapping("/config/list")
    @SaCheckPermission("file:config:list")
    public Result<List<FileConfig>> configs() {
        tenant();
        return Result.ok(
                fileConfigMapper.selectList(
                        Wrappers.<FileConfig>lambdaQuery().orderByDesc(FileConfig::getId)));
    }

    @GetMapping("/upload/options")
    @SaCheckPermission("file:list:upload")
    public Result<List<Option>> options() {
        tenant();
        var platforms =
                filePlatformConfigMapper.selectList(
                        Wrappers.<FilePlatformConfig>lambdaQuery()
                                .select(FilePlatformConfig::getId)
                                .eq(FilePlatformConfig::getUsable, YES));
        if (platforms.isEmpty()) return Result.ok(List.of());
        return Result.ok(
                fileConfigMapper
                        .selectList(
                                Wrappers.<FileConfig>lambdaQuery()
                                        .eq(FileConfig::getUsable, YES)
                                        .in(
                                                FileConfig::getPlatformId,
                                                platforms.stream()
                                                        .map(FilePlatformConfig::getId)
                                                        .toList()))
                        .stream()
                        .map(
                                c ->
                                        new Option(
                                                c.getCode(),
                                                c.getName(),
                                                c.getIsDefault(),
                                                c.getMode(),
                                                c.getMaxBytes(),
                                                c.getExtensions()))
                        .toList());
    }

    @PostMapping("/config/save")
    @SaCheckPermission("file:config:edit")
    public Result<Long> config(@RequestBody FileConfig body) {
        return Result.ok(fileSettingsService.saveConfig(body));
    }

    @PostMapping("/config/deleteById/{id}")
    @SaCheckPermission("file:config:delete")
    public Result<Void> deleteConfig(@PathVariable Long id) {
        fileSettingsService.deleteConfig(id);
        return Result.ok();
    }

    @GetMapping("/config/grants/{id}")
    @SaCheckPermission("file:config:grant")
    public Result<List<Long>> grants(@PathVariable Long id) {
        tenant();
        return Result.ok(
                fileConfigGrantMapper
                        .selectList(
                                Wrappers.<FileConfigGrant>lambdaQuery()
                                        .eq(FileConfigGrant::getConfigId, id))
                        .stream()
                        .map(FileConfigGrant::getCredentialId)
                        .toList());
    }

    @PostMapping("/config/grant")
    @SaCheckPermission("file:config:grant")
    public Result<Void> grant(@RequestBody Grant body) {
        fileSettingsService.grant(body.id(), body.credentialIds());
        return Result.ok();
    }

    private static void page(int current, int size) {
        tenant();
        require(user() != null && current > 0 && size >= 1 && size <= 100, "分页参数无效");
    }

    /** 文件列表筛选仅提供平台编号和名称，不下发接入配置。 */
    public record PlatformOption(Long id, String name) {}

    @GetMapping("/platform/options")
    @SaCheckPermission("file:list:list")
    public Result<List<PlatformOption>> platformOptions() {
        tenant();
        return Result.ok(
                filePlatformConfigMapper
                        .selectList(
                                Wrappers.<FilePlatformConfig>lambdaQuery()
                                        .select(
                                                FilePlatformConfig::getId,
                                                FilePlatformConfig::getName)
                                        .orderByDesc(FilePlatformConfig::getId))
                        .stream()
                        .map(p -> new PlatformOption(p.getId(), p.getName()))
                        .toList());
    }

    @GetMapping("/page")
    @SaCheckPermission("file:list:list")
    public Result<Page<FileView>> files(
            @RequestParam(defaultValue = "1") int current,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(required = false) Long platformId,
            @RequestParam(required = false) FileCategory category,
            @RequestParam(required = false) String keyword) {
        page(current, size);
        boolean other = category == FileCategory.OTHER;
        Set<String> extensions =
                other
                        ? Arrays.stream(FileCategory.values())
                                .flatMap(c -> c.extensions().stream())
                                .collect(Collectors.toSet())
                        : category == null ? Set.of() : category.extensions();
        return Result.ok(
                fileInfoMapper.files(
                        new Page<>(current, size),
                        StpUtil.hasPermission("file:list:manage") ? null : user(),
                        keyword,
                        platformId,
                        extensions,
                        other));
    }

    @GetMapping("/task/page")
    @SaCheckPermission("file:task:list")
    public Result<Page<FileTask>> tasks(
            @RequestParam(defaultValue = "1") int current,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(required = false) String keyword) {
        page(current, size);
        return Result.ok(
                fileTaskMapper.selectPage(
                        new Page<FileTask>(current, size),
                        Wrappers.<FileTask>lambdaQuery()
                                .eq(
                                        !StpUtil.hasPermission("file:task:manage"),
                                        FileTask::getCreateId,
                                        user())
                                .like(
                                        keyword != null && !keyword.isBlank(),
                                        FileTask::getFileName,
                                        keyword)
                                .orderByDesc(FileTask::getId)));
    }

    public record Capability(
            boolean multipart, boolean direct, boolean directPart, boolean download) {}

    /** 查询实际平台能力，不向前端返回原始 SDK 对象和凭证。 */
    @GetMapping("/platform/capability/{id}")
    @SaCheckPermission("file:platform:list")
    public Result<Capability> capability(@PathVariable Long id) {
        tenant();
        var client = registry.client(fileAccess.platform(id));
        var multipart = client.isSupportMultipartUpload();
        var signed = client.getPresignedUrlSupportInfo();
        boolean resumable =
                Boolean.TRUE.equals(multipart.getIsSupport())
                        && Boolean.TRUE.equals(multipart.getIsSupportListParts());
        return Result.ok(
                new Capability(
                        resumable,
                        Boolean.TRUE.equals(signed.getIsSupportUpload()),
                        resumable && Boolean.TRUE.equals(signed.getIsSupportUploadPart()),
                        Boolean.TRUE.equals(signed.getIsSupportDownload())));
    }
}
