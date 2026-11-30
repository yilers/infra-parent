package io.github.yilers.shortlink.mapper;

import com.baomidou.mybatisplus.annotation.InterceptorIgnore;

import io.github.yilers.shortlink.entity.ShortlinkDomain;
import io.github.yilers.web.mybatis.CustomMapper;

import org.apache.ibatis.annotations.Param;

/** 短链域名数据访问。默认保留租户过滤。 */
public interface ShortlinkDomainMapper extends CustomMapper<ShortlinkDomain> {
    /** 唯一跨租户公开查询：按登记域名定位租户，同时拒绝停用或已删除租户。 */
    @InterceptorIgnore(tenantLine = "true")
    ShortlinkDomain findForRedirect(@Param("host") String host);
}
