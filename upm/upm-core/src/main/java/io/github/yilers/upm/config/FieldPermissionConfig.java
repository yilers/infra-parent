package io.github.yilers.upm.config;

import io.github.yilers.api.permission.field.*;
import io.github.yilers.upm.request.UserBatchRowRequest;
import io.github.yilers.upm.request.UserRequest;
import io.github.yilers.upm.response.UserManagementResponse;
import java.util.stream.Stream;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** 只登记用户管理的响应与写入类型，登录和个人中心使用各自的契约。 */
@Configuration(proxyBeanMethods = false)
public class FieldPermissionConfig {
    @Bean
    public FieldDefinitionProvider upmFieldDefinitions() {
        return () -> Stream.of(UserManagementResponse.class, UserRequest.class, UserBatchRowRequest.class)
                .flatMap(type -> FieldDefinition.fromType(type).stream()).distinct().toList();
    }
}
