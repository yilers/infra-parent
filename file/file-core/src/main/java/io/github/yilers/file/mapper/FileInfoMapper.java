package io.github.yilers.file.mapper;

import com.baomidou.mybatisplus.annotation.InterceptorIgnore;
import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;

import io.github.yilers.file.entity.FileInfo;
import io.github.yilers.file.model.FileView;

import org.apache.ibatis.annotations.Param;

import java.util.Set;

/** 以物理对象实际所在平台筛选，避免依赖可调整的上传规则。 */
public interface FileInfoMapper extends BaseMapper<FileInfo> {
    /** 仅在首次公开分享时分配标识。并发请求共享数据库中先写入的值。 */
    int assignPublicCode(@Param("id") Long id, @Param("code") String code);

    String publicCode(@Param("id") Long id);

    /** 匿名访问只允许按全局唯一标识定位租户及文件，实际读取恢复租户隔离。 */
    @InterceptorIgnore(tenantLine = "true")
    FileInfo locatePublicFile(@Param("code") String code);

    Page<FileView> files(
            Page<FileView> page,
            @Param("creator") Long creator,
            @Param("keyword") String keyword,
            @Param("platformId") Long platformId,
            @Param("extensions") Set<String> extensions,
            @Param("exclude") boolean exclude);
}
