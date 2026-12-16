package io.github.yilers.upm.controller;

import cn.dev33.satoken.annotation.SaIgnore;
import cn.dev33.satoken.stp.StpUtil;
import com.github.xiaoymin.knife4j.annotations.ApiSupport;
import io.github.yilers.core.util.Result;
import io.github.yilers.redisson.DistributedLock;
import io.github.yilers.redisson.DistributedRateLimiter;
import io.github.yilers.upm.handler.AuthHandler;
import io.github.yilers.upm.handler.ThirdAuthLoginHandler;
import io.github.yilers.upm.request.LoginRequest;
import io.github.yilers.upm.request.MfaVerifyRequest;
import io.github.yilers.upm.request.ThirdAuthLoginAuthorizeRequest;
import io.github.yilers.upm.request.ThirdAuthLoginRequest;
import io.github.yilers.upm.response.LoginResponse;
import io.github.yilers.upm.response.ThirdAuthAuthorizeResponse;
import io.github.yilers.upm.response.ThirdAuthPlatformResponse;
import io.github.yilers.web.log.SysLog;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@Slf4j
@RestController
@RequestMapping("/auth")
@RequiredArgsConstructor
@Tag(name = "认证")
@ApiSupport(order = 30, author = "yilers")
public class AuthController {
    private final AuthHandler authHandler;
    private final ThirdAuthLoginHandler thirdAuthLoginHandler;

    @SaIgnore
    @PostMapping("/admin")
    @Operation(summary = "登录")
    @SysLog(module = "认证模块", value = "登录", hideFieldList = "password")
    public Result<LoginResponse> login(@Validated @RequestBody LoginRequest loginRequest) {
        LoginResponse login = authHandler.login(loginRequest);
        return Result.ok(login);
    }

    @SaIgnore
    @PostMapping("/third/authorize")
    @Operation(summary = "生成第三方账号登录授权地址")
    public Result<ThirdAuthAuthorizeResponse> thirdAuthorize(
            @Validated @RequestBody ThirdAuthLoginAuthorizeRequest request) {
        return Result.ok(thirdAuthLoginHandler.authorize(request));
    }

    @SaIgnore
    @GetMapping("/third/platforms")
    @Operation(summary = "查询租户已启用的第三方登录平台",
            description = "登录页可据此动态展示入口；只返回服务端已接入且租户已启用的平台。")
    public Result<List<ThirdAuthPlatformResponse>> thirdPlatforms(@RequestParam String tenantCode) {
        return Result.ok(thirdAuthLoginHandler.findEnabledPlatforms(tenantCode));
    }

    @SaIgnore
    @PostMapping("/third/login")
    @Operation(summary = "使用第三方账号登录")
    @SysLog(module = "认证模块", value = "第三方账号登录", hideFieldList = {"authCode", "state"})
    public Result<LoginResponse> thirdLogin(@Validated @RequestBody ThirdAuthLoginRequest request) {
        return Result.ok(thirdAuthLoginHandler.login(request));
    }

    @SaIgnore
    @PostMapping("/mfa/verify")
    @Operation(summary = "使用动态验证码或恢复码完成登录，首次强制绑定时返回恢复码")
    @SysLog(module = "认证模块", value = "双因素登录验证或首次绑定", recordParams = false)
    public Result<LoginResponse> verify(@RequestBody MfaVerifyRequest request) {
        return Result.ok(authHandler.verify(request));
    }

    @PostMapping("/logout")
    @Operation(summary = "登出")
    @SysLog(module = "认证模块", value = "登出")
    public Result<LoginResponse> logout() {
        try {
            long userId = StpUtil.getLoginIdAsLong();
            authHandler.logout(userId);
        } catch (Exception e) {
            log.error("退出出错", e);
        }
        return Result.ok();
    }
}
