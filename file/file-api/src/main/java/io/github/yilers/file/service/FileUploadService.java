package io.github.yilers.file.service;

import io.github.yilers.file.entity.FileInfo;
import io.github.yilers.file.model.Upload.*;

import java.io.InputStream;
import java.util.List;

/** 用户及外部调用者共用上传契约，身份由宿主在调用前建立。输入流由调用者关闭。 */
public interface FileUploadService {
    Plan init(Init input);

    FileInfo upload(Metadata metadata, InputStream content, long size);

    void part(Long taskId, int number, InputStream content, long size);

    List<Signed> presign(Task task);

    Plan progress(Long taskId);

    FileInfo complete(Long taskId);

    void abort(Long taskId);
}
