package io.github.yilers.notice.controller;

import io.github.yilers.auth.api.ApiPermission;
import io.github.yilers.core.util.Result;
import io.github.yilers.notice.request.ExternalMailRequest;
import io.github.yilers.notice.request.ExternalMessageRequest;
import io.github.yilers.notice.service.NoticeExternalService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** 外部通知 HTTP 入口，签名、接口权限和租户上下文由公共认证层校验。 */
@RestController
@RequestMapping("/open-api/notice")
@RequiredArgsConstructor
@Tag(name = "通知系统调用接口")
public class NoticeExternalController {
    private final NoticeExternalService service;

    @PostMapping("/mail/send")
    @ApiPermission(code = "notice:mail:send", name = "发送邮件", group = "通知服务")
    @Operation(summary = "提交邮件发送任务，返回任务 ID")
    public Result<String> sendMail(@Valid @RequestBody ExternalMailRequest request) {
        return Result.ok(service.sendMail(request).toString());
    }

    @PostMapping("/message/publish")
    @ApiPermission(code = "notice:message:publish", name = "发布定向站内通知", group = "通知服务")
    @Operation(summary = "提交定向站内通知，返回任务 ID")
    public Result<String> publishMessage(@Valid @RequestBody ExternalMessageRequest request) {
        return Result.ok(service.publishMessage(request, false).toString());
    }

    @PostMapping("/message/publish-all")
    @ApiPermission(code = "notice:message:publish-all", name = "发布全员公告", group = "通知服务")
    @Operation(summary = "提交本租户全员公告，返回任务 ID")
    public Result<String> publishAll(@Valid @RequestBody ExternalMessageRequest request) {
        return Result.ok(service.publishMessage(request, true).toString());
    }
}
