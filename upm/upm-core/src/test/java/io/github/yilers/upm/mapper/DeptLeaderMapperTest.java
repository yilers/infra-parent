package io.github.yilers.upm.mapper;

import com.baomidou.mybatisplus.core.MybatisConfiguration;
import com.baomidou.mybatisplus.core.MybatisSqlSessionFactoryBuilder;
import com.baomidou.mybatisplus.extension.plugins.MybatisPlusInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.TenantLineInnerInterceptor;
import io.github.yilers.upm.permission.CustomTenantHandler;
import io.github.yilers.upm.response.DeptLeaderResponse;
import io.github.yilers.web.context.RequestContextHolder;
import org.apache.ibatis.builder.xml.XMLMapperBuilder;
import org.apache.ibatis.datasource.unpooled.UnpooledDataSource;
import org.apache.ibatis.io.Resources;
import org.apache.ibatis.mapping.Environment;
import org.apache.ibatis.transaction.jdbc.JdbcTransactionFactory;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

class DeptLeaderMapperTest {

    @ParameterizedTest
    @ValueSource(strings = {"MySQL", "PostgreSQL"})
    void loadsCurrentLabelsInOneQueryWithinCurrentTenant(String mode) throws Exception {
        var dataSource = new UnpooledDataSource(
                "org.h2.Driver", "jdbc:h2:mem:dept_leader_" + UUID.randomUUID() + ";MODE=" + mode, "sa", "");
        var configuration = new MybatisConfiguration();
        configuration.setEnvironment(new Environment("test", new JdbcTransactionFactory(), dataSource));
        var interceptor = new MybatisPlusInterceptor();
        interceptor.addInnerInterceptor(new TenantLineInnerInterceptor(new CustomTenantHandler()));
        configuration.addInterceptor(interceptor);
        String resource = "mapper/DeptLeaderMapper.xml";
        try (var input = Resources.getResourceAsStream(resource)) {
            new XMLMapperBuilder(input, configuration, resource, configuration.getSqlFragments()).parse();
        }

        RequestContextHolder.setTenantId(1L);
        try (var session = new MybatisSqlSessionFactoryBuilder().build(configuration).openSession(true)) {
            try (var statement = session.getConnection().createStatement()) {
                statement.execute("CREATE TABLE upm_dept (id BIGINT, dept_name VARCHAR(30), deleted INT, tenant_id BIGINT)");
                statement.execute("CREATE TABLE upm_user (id BIGINT, name VARCHAR(30), dept_id BIGINT, deleted INT, tenant_id BIGINT)");
                statement.execute("""
                        CREATE TABLE upm_dept_leader (
                            dept_id BIGINT, user_id BIGINT, leader_type INT,
                            start_date DATE, end_date DATE, tenant_id BIGINT
                        )
                        """);
                statement.execute("""
                        INSERT INTO upm_dept VALUES
                            (10, '任职部门', 0, 1), (20, '归属部门', 0, 1), (30, '旧部门', 1, 1),
                            (40, '其他租户部门', 0, 2)
                        """);
                statement.execute("""
                        INSERT INTO upm_user VALUES (1, '张三', 20, 0, 1), (2, '李四', 40, 0, 1),
                            (3, '其他租户用户', 40, 0, 2), (4, '王五', 20, 0, 1)
                        """);
                statement.execute("""
                        INSERT INTO upm_dept_leader VALUES
                            (10, 1, 1, DATE '2026-12-01', NULL, 1),
                            (30, 2, 2, DATE '2026-12-01', NULL, 1),
                            (40, 3, 1, DATE '2026-12-01', NULL, 2),
                            (20, 1, 2, DATE '2026-12-01', DATE '2026-12-07', 1),
                            (20, 2, 1, DATE '2026-12-08', NULL, 1),
                            (20, 4, 2, DATE '2026-12-01', NULL, 1)
                        """);
            }
            var labels = session.getMapper(DeptLeaderMapper.class)
                    .findCurrentResponsesByUserIds(List.of(1L, 2L, 3L), LocalDate.of(2026, 12, 7));

            assertEquals(List.of(1L, 2L), labels.stream().map(DeptLeaderResponse::getUserId).toList());
            assertEquals("张三", labels.getFirst().getUserName());
            assertEquals("任职部门", labels.getFirst().getDeptName());
            assertEquals("归属部门", labels.getFirst().getUserDeptName());
            assertEquals("已删除部门", labels.getLast().getDeptName());
            assertEquals("已删除部门", labels.getLast().getUserDeptName());
        } finally {
            RequestContextHolder.clear();
        }
    }
}
