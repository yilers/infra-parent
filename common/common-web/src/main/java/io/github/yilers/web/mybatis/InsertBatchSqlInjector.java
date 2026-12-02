package io.github.yilers.web.mybatis;

import com.baomidou.mybatisplus.core.injector.AbstractMethod;
import com.baomidou.mybatisplus.core.injector.DefaultSqlInjector;
import com.baomidou.mybatisplus.core.metadata.TableInfo;
import com.baomidou.mybatisplus.extension.injector.methods.InsertBatchSomeColumn;
import org.apache.ibatis.mapping.MappedStatement;
import org.apache.ibatis.session.Configuration;

import java.util.List;

/** 在 MyBatis-Plus 内置方法之外注册项目通用的 Mapper 操作。 */
public class InsertBatchSqlInjector extends DefaultSqlInjector {
    @Override
    public List<AbstractMethod> getMethodList(Configuration configuration, Class<?> mapperClass, TableInfo tableInfo) {
        List<AbstractMethod> methodList = super.getMethodList(configuration, mapperClass, tableInfo);
        methodList.add(new InsertBatchSomeColumn());
        if (CustomMapper.class.isAssignableFrom(mapperClass) && tableInfo.havePK()) {
            methodList.add(new ForceDelete("forceDeleteById", "DELETE FROM %s WHERE %s = #{id}"));
            methodList.add(new ForceDelete("forceDeleteByIds", """
                    <script>
                        DELETE FROM %s
                        WHERE
                        <choose>
                            <when test="ids != null and !ids.isEmpty()">
                                %s IN
                                <foreach collection="ids" item="id" open="(" separator="," close=")">
                                    #{id}
                                </foreach>
                            </when>
                            <otherwise>1 = 0</otherwise>
                        </choose>
                    </script>
                    """));
        }
        return methodList;
    }

    /** 按实体映射生成物理 DELETE，保留 MyBatis-Plus 的租户和防全表删除拦截。 */
    private static final class ForceDelete extends AbstractMethod {
        private final String sqlTemplate;

        private ForceDelete(String methodName, String sqlTemplate) {
            super(methodName);
            this.sqlTemplate = sqlTemplate;
        }

        @Override
        public MappedStatement injectMappedStatement(
                Class<?> mapperClass, Class<?> modelClass, TableInfo tableInfo) {
            String sql = sqlTemplate.formatted(tableInfo.getTableName(), tableInfo.getKeyColumn());
            return addDeleteMappedStatement(mapperClass, createSqlSource(configuration, sql, modelClass));
        }
    }
}
