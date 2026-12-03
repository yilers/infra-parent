package io.github.yilers.sso.client;

import cn.dev33.satoken.annotation.SaIgnore;
import io.github.yilers.core.util.Result;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.*;

/** 客户端 HTTP 入口，内嵌页面和独立前端共用。 */
@RestController
@RequestMapping("/sso")
@RequiredArgsConstructor
@ConditionalOnProperty(prefix = "upm.sso.client", name = "client-id")
@ConditionalOnProperty(prefix = "upm.sso.client", name = "web-enabled", matchIfMissing = true)
public class UpmSsoClientController {
    private final UpmSsoClientService service;

    @SaIgnore
    @GetMapping("/config")
    public Result<UpmSsoClientService.PublicConfig> config() {
        return Result.ok(service.publicConfig());
    }

    @SaIgnore
    @PostMapping(value = "/login", consumes = MediaType.APPLICATION_JSON_VALUE)
    public Result<UpmSsoClientService.LoginResponse> login(@Valid @RequestBody TicketRequest request,
                                                            HttpServletResponse response) {
        response.setHeader(HttpHeaders.CACHE_CONTROL, "no-store");
        return Result.ok(service.login(request.ticket()));
    }

    @GetMapping("/current")
    public Result<UpmSsoLoginContext> current(HttpServletResponse response) {
        response.setHeader(HttpHeaders.CACHE_CONTROL, "no-store");
        return Result.ok(service.current());
    }

    @SaIgnore
    @GetMapping("/pushC")
    public Object pushClientMessage() {
        return service.receiveLogout();
    }

    @PostMapping("/logout")
    public Result<Void> logout() {
        service.logout();
        return Result.ok();
    }

    public record TicketRequest(@NotBlank @Size(max = 512) String ticket) {}
}
