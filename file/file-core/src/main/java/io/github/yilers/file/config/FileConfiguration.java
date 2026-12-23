package io.github.yilers.file.config;

import com.baomidou.mybatisplus.extension.plugins.MybatisPlusInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.TenantLineInnerInterceptor;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.beans.factory.SmartInitializingSingleton;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** 仅扫描文件Mapper；租户、分页、乐观锁拦截器由宿主统一提供。 */
@Configuration
@MapperScan("io.github.yilers.file.mapper")
public class FileConfiguration {
    /** 宿主缺少覆盖文件表的租户插件时直接拒绝启动，不能仅凭文档约定保护数据。 */
    @Bean
    public SmartInitializingSingleton fileTenantIsolationValidator(
            MybatisPlusInterceptor interceptor) {
        return () -> {
            boolean covered =
                    interceptor.getInterceptors().stream()
                            .filter(item -> item instanceof TenantLineInnerInterceptor)
                            .map(item -> (TenantLineInnerInterceptor) item)
                            .anyMatch(
                                    item ->
                                            java.util.List.of(
                                                            "file_info",
                                                            "file_storage",
                                                            "file_task",
                                                            "file_part",
                                                            "file_platform_config",
                                                            "file_config",
                                                            "file_config_grant")
                                                    .stream()
                                                    .noneMatch(
                                                            item.getTenantLineHandler()
                                                                    ::ignoreTable));
            if (!covered) throw new IllegalStateException("File租户拦截器未加入MyBatis-Plus插件链");
        };
    }
}
