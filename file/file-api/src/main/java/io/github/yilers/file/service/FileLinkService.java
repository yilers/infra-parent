package io.github.yilers.file.service;

import io.github.yilers.file.entity.FileInfo;
import io.github.yilers.file.model.FileLink;
import io.github.yilers.file.model.FileView;

import java.io.OutputStream;

/** 文件访问契约。调用方先校验操作权限，服务层再次校验资源归属。 */
public interface FileLinkService {
    /** 查询实际存储位置，不返回平台凭证。 */
    FileView detail(Long id, boolean includeLocation);

    /** 仅允许白名单格式，按配置签发短期预览地址。 */
    FileLink preview(Long id);

    /** 私有文件限时分享，公开文件返回稳定的对象地址。 */
    FileLink share(Long id, Integer seconds);

    /** 按不透明票据读取本地内容，无效或过期返回空。 */
    LocalFile resolve(String ticket);

    record LocalFile(FileInfo info, Reader reader) {}

    @FunctionalInterface
    interface Reader {
        void write(OutputStream out, long offset, long length);
    }
}
