package io.github.yilers.file.controller;

import static io.github.yilers.file.service.FileAccess.require;

import cn.dev33.satoken.annotation.*;
import cn.dev33.satoken.stp.StpUtil;

import io.github.yilers.core.util.Result;
import io.github.yilers.file.entity.*;
import io.github.yilers.file.model.FileLink;
import io.github.yilers.file.model.FileView;
import io.github.yilers.file.model.Upload.*;
import io.github.yilers.file.service.*;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;

import jakarta.servlet.http.*;

import lombok.RequiredArgsConstructor;

import org.springframework.web.bind.annotation.*;

import java.io.IOException;
import java.util.List;

/** 文件上传与访问。仅通过经过认证的调用上下文识别所属租户。 */
@org.springframework.boot.autoconfigure.condition.ConditionalOnProperty(
        name = "file.http.enabled",
        matchIfMissing = true)
@RestController
@RequiredArgsConstructor
@Tag(name = "文件上传与访问")
@RequestMapping("/file")
public class FileController {
    private final FileUploadService fileUploadService;
    private final FileService fileService;
    private final FileLinkService fileLinkService;

    public record Reference(Long id) {}

    @PostMapping("/upload")
    @SaCheckPermission("file:list:upload")
    @Operation(summary = "后端普通上传")
    public Result<FileInfo> upload(
            @RequestParam(required = false) String configCode, @RequestPart("file") Part file)
            throws IOException {
        var input = new Metadata(configCode, file.getSubmittedFileName(), null, null, null);
        try (var stream = file.getInputStream()) {
            return Result.ok(fileUploadService.upload(input, stream, file.getSize()));
        }
    }

    @PostMapping("/upload/part")
    @SaCheckPermission("file:list:upload")
    @Operation(summary = "后端上传单个分片")
    public Result<Void> part(
            @RequestParam Long taskId, @RequestParam int partNumber, @RequestPart("file") Part file)
            throws IOException {
        try (var stream = file.getInputStream()) {
            fileUploadService.part(taskId, partNumber, stream, file.getSize());
            return Result.ok();
        }
    }

    @PostMapping("/upload/init")
    @SaCheckPermission("file:list:upload")
    @Operation(summary = "选择上传模式或恢复任务")
    public Result<Plan> init(@RequestBody Init input) {
        return Result.ok(fileUploadService.init(input));
    }

    @PostMapping("/upload/presign")
    @SaCheckPermission("file:list:upload")
    @Operation(summary = "申请直传或分片地址")
    public Result<List<Signed>> uploadPresign(@RequestBody Task input) {
        return Result.ok(fileUploadService.presign(input));
    }

    @PostMapping("/upload/progress")
    @SaCheckPermission("file:list:upload")
    @Operation(summary = "按存储端实际分片恢复进度")
    public Result<Plan> progress(@RequestBody Task input) {
        return Result.ok(fileUploadService.progress(input.taskId()));
    }

    @PostMapping("/upload/complete")
    @SaCheckPermission("file:list:upload")
    @Operation(summary = "校验并确认文件")
    public Result<FileInfo> complete(@RequestBody Task input) {
        return Result.ok(fileUploadService.complete(input.taskId()));
    }

    @PostMapping("/upload/abort")
    @SaCheckPermission(
            value = {"file:task:abort", "file:list:upload"},
            mode = SaMode.OR)
    @Operation(summary = "取消未完成的任务")
    public Result<Void> abort(@RequestBody Task input) {
        fileUploadService.abort(input.taskId());
        return Result.ok();
    }

    @PostMapping("/findById")
    @SaCheckPermission("file:list:list")
    @Operation(summary = "读取文件信息")
    public Result<FileInfo> findById(@RequestBody Reference input) {
        return Result.ok(fileService.findById(input.id()));
    }

    @PostMapping("/presign")
    @SaCheckPermission("file:list:download")
    @Operation(summary = "获取临时下载地址")
    public Result<Signed> presign(@RequestBody Reference input) {
        return Result.ok(fileService.presign(input.id()));
    }

    @PostMapping("/deleteById")
    @SaCheckPermission("file:list:delete")
    @Operation(summary = "删除文件")
    public Result<Void> deleteById(@RequestBody Reference input) {
        fileService.deleteById(input.id());
        return Result.ok();
    }

    @GetMapping("/download/{id}")
    @SaCheckPermission("file:list:download")
    @Operation(summary = "下载文件")
    public void download(
            @PathVariable Long id,
            @RequestHeader(value = "Range", required = false) String range,
            HttpServletResponse response)
            throws IOException {
        FileDownload.write(fileService, id, range, response);
    }

    public record Rename(Long id, String name) {}

    @PostMapping("/rename")
    @SaCheckPermission("file:list:rename")
    @Operation(summary = "重命名文件")
    public Result<Void> rename(@RequestBody Rename input) {
        fileService.rename(input.id(), input.name());
        return Result.ok();
    }

    /** 业务后端需要一次提交多份小附件时使用，前端队列仍按文件独立提交。 */
    @PostMapping("/upload/batch")
    @SaCheckPermission("file:list:upload")
    @Operation(summary = "批量上传小文件")
    @org.springframework.transaction.annotation.Transactional(rollbackFor = Exception.class)
    public Result<List<FileInfo>> batch(
            @RequestParam(required = false) String configCode,
            @RequestPart("files") List<Part> files)
            throws IOException {
        require(!files.isEmpty() && files.size() <= 20, "每次最多上传20个文件");
        List<FileInfo> results = new java.util.ArrayList<>();
        for (var file : files) {
            var input = new Metadata(configCode, file.getSubmittedFileName(), null, null, null);
            try (var stream = file.getInputStream()) {
                results.add(fileUploadService.upload(input, stream, file.getSize()));
            }
        }
        return Result.ok(results);
    }

    public record References(List<Long> ids) {
        List<Long> checked() {
            require(
                    ids != null
                            && !ids.isEmpty()
                            && ids.size() <= 100
                            && ids.stream().allMatch(java.util.Objects::nonNull),
                    "文件编号列表无效");
            return ids.stream().distinct().toList();
        }
    }

    @PostMapping("/findByIds")
    @SaCheckPermission("file:list:list")
    @Operation(summary = "批量查询文件")
    public Result<List<FileInfo>> findByIds(@RequestBody References input) {
        return Result.ok(fileService.findByIds(input.checked()));
    }

    @PostMapping("/deleteByIds")
    @SaCheckPermission("file:list:delete")
    @Operation(summary = "批量删除文件")
    public Result<Void> deleteByIds(@RequestBody References input) {
        fileService.deleteByIds(input.checked());
        return Result.ok();
    }

    @PostMapping("/url/batch")
    @SaCheckPermission("file:list:download")
    @Operation(summary = "批量返回登录下载路径")
    public Result<java.util.Map<Long, String>> paths(@RequestBody References input) {
        var paths = new java.util.LinkedHashMap<Long, String>();
        for (var file : fileService.findByIds(input.checked()))
            paths.put(file.getId(), "/file/download/" + file.getId());
        return Result.ok(paths);
    }

    @GetMapping("/preview/{id}")
    @SaCheckPermission("file:list:download")
    @Operation(summary = "在线预览，支持单段 Range，其他格式按附件下载")
    public void preview(
            @PathVariable Long id,
            @RequestHeader(value = "Range", required = false) String range,
            HttpServletResponse response)
            throws IOException {
        FileDownload.write(fileService, id, range, response, true);
    }

    @GetMapping("/detail/{id}")
    @SaCheckPermission("file:list:list")
    @Operation(summary = "文件详情，下载授权用户可查看对象路径")
    public Result<FileView> detail(@PathVariable Long id) {
        return Result.ok(fileLinkService.detail(id, StpUtil.hasPermission("file:list:download")));
    }

    @GetMapping("/previewUrl/{id}")
    @SaCheckPermission("file:list:download")
    @Operation(summary = "生成短期预览链接")
    public Result<FileLink> previewUrl(@PathVariable Long id, HttpServletResponse response) {
        response.setHeader("Cache-Control", "no-store");
        return Result.ok(fileLinkService.preview(id));
    }

    public record Share(Long id, Integer seconds) {}

    @PostMapping("/share")
    @SaCheckPermission({"file:list:download", "file:list:share"})
    @Operation(summary = "生成公开链接或限时分享链接，私有文件允许 900、3600、43200、86400 秒")
    public Result<FileLink> share(@RequestBody Share input, HttpServletResponse response) {
        response.setHeader("Cache-Control", "no-store");
        return Result.ok(fileLinkService.share(input.id(), input.seconds()));
    }
}
