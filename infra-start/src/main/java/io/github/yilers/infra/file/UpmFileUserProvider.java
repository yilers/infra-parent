package io.github.yilers.infra.file;

import io.github.yilers.file.service.FileUserProvider;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.service.UserService;

import lombok.RequiredArgsConstructor;

import org.springframework.stereotype.Component;

/** 仅查询文件上传人的展示姓名，复用宿主租户隔离。 */
@Component
@RequiredArgsConstructor
public class UpmFileUserProvider implements FileUserProvider {
    private final UserService userService;

    @Override
    public String displayName(Long userId) {
        var user = userService.lambdaQuery().select(User::getName).eq(User::getId, userId).one();
        return user == null ? null : user.getName();
    }
}
