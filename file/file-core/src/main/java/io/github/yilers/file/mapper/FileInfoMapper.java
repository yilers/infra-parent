package io.github.yilers.file.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;

import io.github.yilers.file.entity.FileInfo;
import io.github.yilers.file.model.FileView;

import org.apache.ibatis.annotations.Param;

import java.util.Set;

/** 以物理对象实际所在平台筛选，避免依赖可调整的上传规则。 */
public interface FileInfoMapper extends BaseMapper<FileInfo> {
    Page<FileView> files(
            Page<FileView> page,
            @Param("creator") Long creator,
            @Param("keyword") String keyword,
            @Param("platformId") Long platformId,
            @Param("extensions") Set<String> extensions,
            @Param("exclude") boolean exclude);
}
