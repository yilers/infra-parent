package io.github.yilers.file.mapper;

import com.baomidou.mybatisplus.annotation.InterceptorIgnore;

import java.time.LocalDateTime;
import java.util.List;

/** 只跨租户扫描清理候选主键，执行时必须恢复租户并锁定复核。 */
public interface FileCleanupMapper {
    record Candidate(Long id, Long tenantId) {}

    @InterceptorIgnore(tenantLine = "true")
    List<Candidate> expired(LocalDateTime now);

    @InterceptorIgnore(tenantLine = "true")
    List<Candidate> unreferenced(LocalDateTime before);
}
