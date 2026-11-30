package io.github.yilers.upm.mapper;

import com.baomidou.mybatisplus.annotation.InterceptorIgnore;
import io.github.yilers.upm.entity.Device;
import io.github.yilers.web.mybatis.CustomMapper;

import java.util.List;

public interface DeviceMapper extends CustomMapper<Device> {

    @InterceptorIgnore(tenantLine = "true")
    List<Device> findAll();
}
