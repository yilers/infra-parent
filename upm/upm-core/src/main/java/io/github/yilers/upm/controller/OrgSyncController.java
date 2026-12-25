package io.github.yilers.upm.controller;

import cn.dev33.satoken.annotation.SaCheckPermission;
import cn.dev33.satoken.annotation.SaCheckRole;
import cn.dev33.satoken.annotation.SaMode;

import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.core.util.Result;
import io.github.yilers.upm.entity.OrgSyncLog;
import io.github.yilers.upm.handler.OrgSyncHandler;
import io.github.yilers.upm.orgsync.OrgSyncProvider.Department;
import io.github.yilers.upm.request.OrgSyncRequest;
import io.github.yilers.upm.response.OrgSyncResponse;
import io.github.yilers.web.log.SysLog;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;

import jakarta.validation.Valid;

import lombok.RequiredArgsConstructor;

import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/thirdAuthConfig/orgSync")
@Tag(name = "第三方组织同步")
@SaCheckRole(
        value = {CommonConst.PLATFORM_ADMIN_ROLE_CODE, CommonConst.TENANT_ADMIN_ROLE_CODE},
        mode = SaMode.OR)
@SaCheckPermission("system:thirdAuth:sync")
@RequiredArgsConstructor
public class OrgSyncController {
    private final OrgSyncHandler handler;

    @GetMapping("/settings")
    @Operation(summary = "查询当前租户同步配置和可选部门、角色")
    public Result<OrgSyncResponse> settings(@RequestParam String platform) {
        return Result.ok(handler.settings(platform));
    }

    @PostMapping("/settings")
    @SaCheckPermission({"system:thirdAuth:sync", "system:thirdAuth:edit"})
    @SysLog(module = "第三方认证", value = "修改组织同步配置")
    @Operation(summary = "设置外部企业标识和组织同步开关")
    public Result<?> configure(@RequestParam String platform, @Valid @RequestBody OrgSyncRequest.Settings settings) {
        handler.configure(platform, settings);
        return Result.ok();
    }

    @GetMapping("/organization")
    @Operation(summary = "使用当前租户的平台应用凭据读取外部企业标识")
    public Result<String> organization(@RequestParam String platform) {
        return Result.ok(handler.organization(platform));
    }

    @GetMapping("/departments")
    @Operation(summary = "查询可同步的外部部门")
    public Result<List<Department>> departments(@RequestParam String platform) {
        return Result.ok(handler.departments(platform));
    }

    @PostMapping("/preview")
    @Operation(summary = "预览组织同步，十分钟内有效")
    public Result<OrgSyncResponse.Preview> preview(@RequestParam String platform,
            @Valid @RequestBody OrgSyncRequest.Options options) {
        return Result.ok(handler.preview(platform, options));
    }

    @PostMapping("/execute")
    @SysLog(module = "第三方认证", value = "执行组织同步", hideFieldList = "password")
    @Operation(summary = "确认一次性预览并提交异步同步，返回批次ID")
    public Result<Long> execute(@RequestParam String platform, @Valid @RequestBody OrgSyncRequest request) {
        return Result.ok(handler.execute(platform, request));
    }

    @GetMapping("/history")
    @Operation(summary = "最近二十次同步进度和结果")
    public Result<List<OrgSyncLog>> history(@RequestParam String platform) {
        return Result.ok(handler.history(platform));
    }
}
