package io.github.yilers.upm.controller;

import cn.dev33.satoken.annotation.SaCheckLogin;
import cn.dev33.satoken.annotation.SaCheckPermission;
import io.github.yilers.core.util.Result;
import io.github.yilers.upm.handler.MfaHandler;
import io.github.yilers.upm.request.MfaProofRequest;
import io.github.yilers.upm.request.MfaVerifyRequest;
import io.github.yilers.upm.response.MfaEnrollment;
import io.github.yilers.upm.response.MfaStatus;
import io.github.yilers.web.log.SysLog;
import io.github.yilers.web.permission.DataPermissionResource;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/** 个人安全设置和管理员重置均需有效登录态，不放在匿名认证路径下。 */
@RestController
@RequestMapping("/user/mfa")
@RequiredArgsConstructor
@SaCheckLogin
@Tag(name = "双因素认证")
public class MfaController {
    private final MfaHandler handler;

    @GetMapping("/status")
    @Operation(summary = "查询本人的验证器绑定状态")
    public Result<MfaStatus> status() {
        return Result.ok(handler.status());
    }

    @PostMapping("/prepare")
    @Operation(summary = "复核本人身份，准备首次绑定或换绑")
    @SysLog(module = "认证模块", value = "申请绑定或换绑验证器", recordParams = false)
    public Result<MfaEnrollment> prepare(@RequestBody MfaProofRequest request) {
        return Result.ok(handler.prepare(request));
    }

    @PostMapping("/bind")
    @Operation(summary = "确认绑定或换绑，返回一次性恢复码并注销旧会话")
    @SysLog(module = "认证模块", value = "确认绑定或换绑验证器", recordParams = false)
    public Result<List<String>> bind(@RequestBody MfaVerifyRequest request) {
        return Result.ok(handler.bind(request));
    }

    @PostMapping("/unbind")
    @Operation(summary = "解除本人验证器绑定并注销旧会话")
    @SysLog(module = "认证模块", value = "解除绑定验证器", recordParams = false)
    public Result<?> unbind(@RequestBody MfaProofRequest request) {
        handler.unbind(request);
        return Result.ok();
    }

    @PostMapping("/recovery/regenerate")
    @Operation(summary = "重新生成恢复码，原恢复码立即失效")
    @SysLog(module = "认证模块", value = "重新生成恢复码", recordParams = false)
    public Result<List<String>> regenerate(@RequestBody MfaProofRequest request) {
        return Result.ok(handler.regenerate(request));
    }

    @PostMapping("/reset/{userId}")
    @Operation(summary = "管理员复核本人身份后重置指定用户的验证器")
    @SaCheckPermission("system:user:mfa:reset")
    @DataPermissionResource(name = "重置双因素认证")
    @SysLog(module = "用户模块", value = "重置双因素认证", hideFieldList = {"password", "code"})
    public Result<?> reset(@PathVariable Long userId, @RequestBody MfaProofRequest request) {
        handler.reset(userId, request);
        return Result.ok();
    }
}
