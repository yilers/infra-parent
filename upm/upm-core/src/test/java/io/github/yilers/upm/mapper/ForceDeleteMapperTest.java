package io.github.yilers.upm.mapper;

import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import com.baomidou.mybatisplus.core.MybatisConfiguration;
import com.baomidou.mybatisplus.core.MybatisSqlSessionFactoryBuilder;
import com.baomidou.mybatisplus.core.toolkit.GlobalConfigUtils;
import com.baomidou.mybatisplus.extension.plugins.MybatisPlusInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.BlockAttackInnerInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.TenantLineInnerInterceptor;
import io.github.yilers.upm.permission.CustomTenantHandler;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.mybatis.CustomMapper;
import io.github.yilers.web.mybatis.InsertBatchSqlInjector;
import org.apache.ibatis.datasource.unpooled.UnpooledDataSource;
import org.apache.ibatis.mapping.Environment;
import org.apache.ibatis.transaction.jdbc.JdbcTransactionFactory;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

/** 使用真实 SQL 验证默认软删、物理删除和租户隔离。 */
class ForceDeleteMapperTest {
    @AfterEach
    void clearContext() {
        RequestContextHolder.clear();
    }

    @ParameterizedTest
    @ValueSource(strings = {"MySQL", "PostgreSQL"})
    void deletesByMappedPrimaryKeyWithinCurrentTenant(String mode) throws Exception {
        var dataSource = new UnpooledDataSource(
                "org.h2.Driver", "jdbc:h2:mem:force_delete_" + UUID.randomUUID() + ";MODE=" + mode, "sa", "");
        var configuration = new MybatisConfiguration();
        configuration.setEnvironment(new Environment("test", new JdbcTransactionFactory(), dataSource));
        GlobalConfigUtils.getGlobalConfig(configuration).setSqlInjector(new InsertBatchSqlInjector());
        var interceptor = new MybatisPlusInterceptor();
        interceptor.addInnerInterceptor(new TenantLineInnerInterceptor(new CustomTenantHandler()));
        interceptor.addInnerInterceptor(new BlockAttackInnerInterceptor());
        configuration.addInterceptor(interceptor);
        configuration.addMapper(TestMapper.class);

        RequestContextHolder.setTenantId(1L);
        try (var session = new MybatisSqlSessionFactoryBuilder().build(configuration).openSession(true)) {
            Connection connection = session.getConnection();
            try (var statement = connection.createStatement()) {
                statement.execute("""
                        CREATE TABLE force_delete_record (
                            record_id BIGINT PRIMARY KEY, tenant_id BIGINT NOT NULL, deleted INT NOT NULL
                        )
                        """);
                statement.execute("""
                        INSERT INTO force_delete_record (record_id, tenant_id, deleted)
                        VALUES (1, 1, 0), (2, 1, 0), (3, 1, 1), (4, 2, 0)
                        """);
            }

            var mapper = session.getMapper(TestMapper.class);
            assertEquals(1, mapper.deleteById(1L));
            assertEquals(Map.of(1L, 1, 2L, 0, 3L, 1, 4L, 0), remainingRows(connection));

            assertEquals(0, mapper.forceDeleteByIds(List.of()));
            assertEquals(0, mapper.forceDeleteByIds(null));
            assertEquals(0, mapper.forceDeleteById(4L));
            assertEquals(Map.of(1L, 1, 2L, 0, 3L, 1, 4L, 0), remainingRows(connection));

            assertEquals(1, mapper.forceDeleteById(1L));
            assertEquals(2, mapper.forceDeleteByIds(List.of(2L, 3L, 4L)));
            assertEquals(Map.of(4L, 0), remainingRows(connection));
        }
    }

    private Map<Long, Integer> remainingRows(Connection connection) throws SQLException {
        Map<Long, Integer> rows = new HashMap<>();
        try (var statement = connection.createStatement();
             var result = statement.executeQuery("SELECT record_id, deleted FROM force_delete_record")) {
            while (result.next()) {
                rows.put(result.getLong(1), result.getInt(2));
            }
        }
        return rows;
    }

    interface TestMapper extends CustomMapper<TestRecord> {}

    @TableName("force_delete_record")
    static class TestRecord {
        @TableId("record_id")
        private Long id;
        @TableLogic(value = "0", delval = "1")
        private Integer deleted;
    }
}
