package io.github.yilers.file.service;

/** 由宿主按当前租户提供显示姓名，未接入时文件详情仅展示创建人 ID。 */
public interface FileUserProvider {
    String displayName(Long userId);
}
