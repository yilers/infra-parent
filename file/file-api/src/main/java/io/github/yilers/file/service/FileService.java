package io.github.yilers.file.service;

import io.github.yilers.file.entity.FileInfo;
import io.github.yilers.file.model.Upload.Signed;

import java.io.OutputStream;
import java.util.List;

/** 文件关联由业务方保存，下载和删除均校验当前调用身份。 */
public interface FileService {
    FileInfo findById(Long id);

    /** 返回顺序与输入一致，任意文件不可访问时整体拒绝。 */
    List<FileInfo> findByIds(List<Long> ids);

    /** 同一事务内移除所有逻辑引用。 */
    void deleteByIds(List<Long> ids);

    void download(Long id, OutputStream output, long offset, long length);

    Signed presign(Long id);

    void rename(Long id, String name);

    void deleteById(Long id);
}
