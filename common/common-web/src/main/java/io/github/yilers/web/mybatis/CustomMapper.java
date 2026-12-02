package io.github.yilers.web.mybatis;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Param;

import java.io.Serializable;
import java.util.Collection;

public interface CustomMapper<T> extends BaseMapper<T> {

    /** 批量插入并返回受影响行数。 */
    int insertBatchSomeColumn(@Param("list") Collection<T> batchList);

    /** 按主键物理删除记录，返回受影响行数。 */
    int forceDeleteById(@Param("id") Serializable id);

    /** 按主键批量物理删除记录，主键集合为空时返回 0。 */
    int forceDeleteByIds(@Param("ids") Collection<? extends Serializable> ids);

}
