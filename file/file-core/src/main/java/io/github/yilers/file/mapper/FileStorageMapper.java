package io.github.yilers.file.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;

import io.github.yilers.file.entity.FileStorage;

/** 物理文件持久化。 */
public interface FileStorageMapper extends BaseMapper<FileStorage> {
    /** 在当前租户下串行化同一记录的状态变更。 */
    FileStorage lock(Long id);
}
