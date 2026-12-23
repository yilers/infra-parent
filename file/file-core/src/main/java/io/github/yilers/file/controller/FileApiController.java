package io.github.yilers.file.controller;

import static io.github.yilers.file.service.FileAccess.require;

import cn.dev33.satoken.annotation.*;

import io.github.yilers.auth.api.*;
import io.github.yilers.core.util.Result;
import io.github.yilers.file.entity.*;
import io.github.yilers.file.model.Upload.*;
import io.github.yilers.file.service.*;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;

import jakarta.servlet.http.*;

import lombok.RequiredArgsConstructor;

import org.springframework.web.bind.annotation.*;

import java.io.IOException;
import java.util.List;

/** 文件服务外部调用。仅通过经过认证的调用上下文识别所属租户。 */
@org.springframework.boot.autoconfigure.condition.ConditionalOnProperty(
        name = "file.http.enabled",
        matchIfMissing = true)
@RestController
@RequiredArgsConstructor
@Tag(name = "文件服务外部调用")
@RequestMapping("/open-api/file")
public class FileApiController {
    private final FileUploadService fileUploadService;
    private final FileService fileService;

    public record Reference(Long id) {}

    /** 即使宿主遗漏机器鉴权拦截器注册，也不允许凭普通登录态调用外部入口。 */
    @ModelAttribute
    public void requireCredential() {
        var caller = ApiCallerContext.current();
        require(
                caller != null
                        && caller.credentialId().equals(FileAccess.credential())
                        && caller.tenantId().equals(FileAccess.tenant()),
                "缺少已验证的文件调用凭证");
    }

    private final tools.jackson.databind.ObjectMapper objectMapper;

    @PostMapping("/upload")
    @ApiPermission(code = "file:upload", name = "上传文件", group = "文件服务", multipart = true)
    @Operation(summary = "后端普通上传")
    public Result<FileInfo> upload(@RequestPart("meta") Part meta, @RequestPart("file") Part file)
            throws IOException {
        Metadata input;
        try (var json = meta.getInputStream()) {
            input = objectMapper.readValue(json, Metadata.class);
        }
        try (var stream = file.getInputStream()) {
            return Result.ok(fileUploadService.upload(input, stream, file.getSize()));
        }
    }

    @PostMapping("/upload/part")
    @ApiPermission(code = "file:upload", name = "上传文件", group = "文件服务", multipart = true)
    @Operation(summary = "后端上传单个分片")
    public Result<Void> part(@RequestPart("meta") Part meta, @RequestPart("file") Part file)
            throws IOException {
        Metadata input;
        try (var json = meta.getInputStream()) {
            input = objectMapper.readValue(json, Metadata.class);
        }
        try (var stream = file.getInputStream()) {
            require(input.partNumber() != null, "缺少分片编号");
            fileUploadService.part(input.taskId(), input.partNumber(), stream, file.getSize());
            return Result.ok();
        }
    }

    @PostMapping("/upload/init")
    @ApiPermission(code = "file:upload", name = "上传文件", group = "文件服务")
    @Operation(summary = "选择上传模式或恢复任务")
    public Result<Plan> init(@RequestBody Init input) {
        return Result.ok(fileUploadService.init(input));
    }

    @PostMapping("/upload/presign")
    @ApiPermission(code = "file:upload:presign", name = "签发上传地址", group = "文件服务")
    @Operation(summary = "申请直传或分片地址")
    public Result<List<Signed>> uploadPresign(@RequestBody Task input) {
        return Result.ok(fileUploadService.presign(input));
    }

    @PostMapping("/upload/progress")
    @ApiPermission(code = "file:upload", name = "上传文件", group = "文件服务")
    @Operation(summary = "按存储端实际分片恢复进度")
    public Result<Plan> progress(@RequestBody Task input) {
        return Result.ok(fileUploadService.progress(input.taskId()));
    }

    @PostMapping("/upload/complete")
    @ApiPermission(code = "file:upload", name = "上传文件", group = "文件服务")
    @Operation(summary = "校验并确认文件")
    public Result<FileInfo> complete(@RequestBody Task input) {
        return Result.ok(fileUploadService.complete(input.taskId()));
    }

    @PostMapping("/upload/abort")
    @ApiPermission(code = "file:upload", name = "上传文件", group = "文件服务")
    @Operation(summary = "取消未完成的任务")
    public Result<Void> abort(@RequestBody Task input) {
        fileUploadService.abort(input.taskId());
        return Result.ok();
    }

    @PostMapping("/findById")
    @ApiPermission(code = "file:query", name = "查询文件", group = "文件服务")
    @Operation(summary = "读取文件信息")
    public Result<FileInfo> findById(@RequestBody Reference input) {
        return Result.ok(fileService.findById(input.id()));
    }

    @PostMapping("/presign")
    @ApiPermission(code = "file:download:presign", name = "签发下载地址", group = "文件服务")
    @Operation(summary = "获取临时下载地址")
    public Result<Signed> presign(@RequestBody Reference input) {
        return Result.ok(fileService.presign(input.id()));
    }

    @PostMapping("/deleteById")
    @ApiPermission(code = "file:delete", name = "删除文件", group = "文件服务")
    @Operation(summary = "删除文件")
    public Result<Void> deleteById(@RequestBody Reference input) {
        fileService.deleteById(input.id());
        return Result.ok();
    }

    @PostMapping("/download")
    @ApiPermission(code = "file:download", name = "下载文件", group = "文件服务")
    @Operation(summary = "下载文件")
    public void download(
            @RequestBody Reference input,
            @RequestHeader(value = "Range", required = false) String range,
            HttpServletResponse response)
            throws IOException {
        FileDownload.write(fileService, input.id(), range, response);
    }
}
