package io.github.yilers.file.controller;

import cn.dev33.satoken.annotation.SaIgnore;

import io.github.yilers.auth.api.PublicTenantEndpoint;
import io.github.yilers.file.service.FileLinkService;
import io.swagger.v3.oas.annotations.Operation;

import jakarta.servlet.http.HttpServletResponse;

import lombok.RequiredArgsConstructor;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.*;

import java.io.IOException;

/** 仅接受服务端签发的临时票据，浏览器媒体元素无需携带登录令牌。 */
@ConditionalOnProperty(name = "file.http.enabled", matchIfMissing = true)
@RestController
@RequiredArgsConstructor
public class FilePublicController {
    private final FileLinkService fileLinkService;

    @SaIgnore
    @PublicTenantEndpoint
    @GetMapping("/public/file/{ticket}")
    @Operation(summary = "通过临时票据访问本地文件")
    public void read(
            @PathVariable String ticket,
            @RequestHeader(value = "Range", required = false) String range,
            HttpServletResponse response)
            throws IOException {
        var local = fileLinkService.resolve(ticket);
        if (local == null) {
            response.setStatus(HttpServletResponse.SC_NOT_FOUND);
            return;
        }
        FileDownload.write(local.info(), local.reader(), range, response, true);
    }
}
