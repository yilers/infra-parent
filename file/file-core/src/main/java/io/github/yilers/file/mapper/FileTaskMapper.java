package io.github.yilers.file.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;

import io.github.yilers.file.entity.FileTask;

/** 跨请求上传任务持久化。 */
public interface FileTaskMapper extends BaseMapper<FileTask> {
    /** 在当前租户下串行化同一记录的状态变更。 */
    FileTask lock(Long id);
}
