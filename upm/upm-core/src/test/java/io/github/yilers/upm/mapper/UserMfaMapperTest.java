package io.github.yilers.upm.mapper;

import com.baomidou.mybatisplus.core.MybatisConfiguration;
import com.baomidou.mybatisplus.core.MybatisSqlSessionFactoryBuilder;
import com.baomidou.mybatisplus.extension.plugins.MybatisPlusInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.TenantLineInnerInterceptor;
import io.github.yilers.upm.permission.CustomTenantHandler;
import io.github.yilers.web.context.RequestContextHolder;
import org.apache.ibatis.builder.xml.XMLMapperBuilder;
import org.apache.ibatis.datasource.unpooled.UnpooledDataSource;
import org.apache.ibatis.io.Resources;
import org.apache.ibatis.mapping.Environment;
import org.apache.ibatis.transaction.jdbc.JdbcTransactionFactory;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

class UserMfaMapperTest {

    @ParameterizedTest
    @ValueSource(strings = {"MySQL", "PostgreSQL"})
    void findsOnlyUnboundAccountsWithinTheRequestedTenant(String mode) throws Exception {
        var dataSource = new UnpooledDataSource(
                "org.h2.Driver", "jdbc:h2:mem:user_mfa_" + UUID.randomUUID() + ";MODE=" + mode, "sa", "");
        var configuration = new MybatisConfiguration();
        configuration.setEnvironment(new Environment("test", new JdbcTransactionFactory(), dataSource));
        var interceptor = new MybatisPlusInterceptor();
        interceptor.addInnerInterceptor(new TenantLineInnerInterceptor(new CustomTenantHandler()));
        configuration.addInterceptor(interceptor);
        String resource = "mapper/UserMfaMapper.xml";
        try (var input = Resources.getResourceAsStream(resource)) {
            new XMLMapperBuilder(input, configuration, resource, configuration.getSqlFragments()).parse();
        }

        RequestContextHolder.setTenantId(1L);
        try (var session = new MybatisSqlSessionFactoryBuilder().build(configuration).openSession(true)) {
            try (var statement = session.getConnection().createStatement()) {
                statement.execute("CREATE TABLE upm_user (id BIGINT, user_type VARCHAR(30), deleted INT, tenant_id BIGINT)");
                statement.execute("CREATE TABLE upm_user_mfa (user_id BIGINT, tenant_id BIGINT)");
                statement.execute("INSERT INTO upm_user VALUES (1,'admin',0,1),(2,'admin',0,2),(3,'user',0,1),(4,'admin',0,1),(5,'admin',1,1)");
                statement.execute("INSERT INTO upm_user_mfa VALUES (1,1),(4,2)");
            }
            UserMfaMapper mapper = session.getMapper(UserMfaMapper.class);
            assertEquals(List.of(4L), mapper.findUnbound(0, "admin", 10));
            assertEquals(List.of(3L, 4L), mapper.findUnbound(0, null, 10));
            assertEquals(List.of(4L), mapper.findUnbound(3, null, 10));
        } finally {
            RequestContextHolder.clear();
        }
    }
}
