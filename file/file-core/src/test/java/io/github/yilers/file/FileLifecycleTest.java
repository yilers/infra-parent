package io.github.yilers.file;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

import com.baomidou.mybatisplus.core.*;
import com.baomidou.mybatisplus.extension.plugins.MybatisPlusInterceptor;
import com.baomidou.mybatisplus.extension.plugins.inner.*;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;

import io.github.yilers.file.entity.*;
import io.github.yilers.file.mapper.*;
import io.github.yilers.file.model.FileAccessMode;
import io.github.yilers.file.model.FileCategory;
import io.github.yilers.file.model.StorageKind;
import io.github.yilers.file.model.Upload.*;
import io.github.yilers.file.service.*;
import io.github.yilers.file.storage.*;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.exception.CommonException;

import net.sf.jsqlparser.expression.LongValue;

import org.apache.ibatis.builder.xml.XMLMapperBuilder;
import org.apache.ibatis.mapping.Environment;
import org.apache.ibatis.transaction.jdbc.JdbcTransactionFactory;
import org.h2.jdbcx.JdbcDataSource;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.beans.factory.support.DefaultListableBeanFactory;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;

import java.io.*;
import java.nio.file.*;
import java.util.*;

/** 实际运行 Mapper、租户拦截器和 LocalPlus，覆盖跨请求恢复、权限和引用生命周期。 */
class FileLifecycleTest {
    @Test
    void lifecycle(@TempDir Path root) throws Exception {
        var data = new JdbcDataSource();
        data.setURL("jdbc:h2:mem:files;MODE=PostgreSQL;DB_CLOSE_DELAY=-1");
        var path = Path.of("../../sql/migration/20261223_file.postgres.sql");
        if (!Files.exists(path)) path = Path.of("sql/migration/20261223_file.postgres.sql");
        try (var connection = data.getConnection();
                var statement = connection.createStatement()) {
            var sql = Files.readString(path).split("INSERT INTO upm_permission")[0];
            // 独立文件模块只跳过 UPM 菜单授权，保留其前后的文件表变更。
            sql +=
                    Files.readString(path.resolveSibling("20261224_file_access.postgres.sql"))
                            .replaceFirst("(?s)-- UPM 分享权限开始.*?-- UPM 分享权限结束", "");
            statement.execute(sql.replaceAll("(?m)^CREATE UNIQUE INDEX .*WHERE .*;$", ""));
        }
        var config =
                new MybatisConfiguration(
                        new Environment("test", new JdbcTransactionFactory(), data));
        var interceptor = new MybatisPlusInterceptor();
        interceptor.addInnerInterceptor(
                new TenantLineInnerInterceptor(
                        () -> new LongValue(RequestContextHolder.getTenantId())));
        interceptor.addInnerInterceptor(
                new PaginationInnerInterceptor(
                        com.baomidou.mybatisplus.annotation.DbType.POSTGRE_SQL));
        interceptor.addInnerInterceptor(new OptimisticLockerInnerInterceptor());
        config.addInterceptor(interceptor);
        config.addMappers("io.github.yilers.file.mapper");
        for (String name :
                List.of(
                        "FileInfoMapper",
                        "FileTaskMapper",
                        "FileStorageMapper",
                        "FileCleanupMapper")) {
            String resource = "mapper/" + name + ".xml";
            try (var xml = getClass().getClassLoader().getResourceAsStream(resource)) {
                new XMLMapperBuilder(xml, config, resource, config.getSqlFragments()).parse();
            }
        }
        var cipher = new StorageSecretCipher("");
        var registry = new StorageRegistry(root.toString(), "", cipher);
        try (var session = new MybatisSqlSessionFactoryBuilder().build(config).openSession(true)) {
            RequestContextHolder.setTenantId(1L);
            RequestContextHolder.setUserId(10L);
            var configs = session.getMapper(FileConfigMapper.class);
            var platforms = session.getMapper(FilePlatformConfigMapper.class);
            var tasks = session.getMapper(FileTaskMapper.class);
            var storage = session.getMapper(FileStorageMapper.class);
            var infos = session.getMapper(FileInfoMapper.class);
            var grants = session.getMapper(FileConfigGrantMapper.class);
            var settings =
                    new FileSettingsServiceImpl(
                            configs, platforms, storage, grants, tasks, infos, registry, cipher,
                            null);
            var access = new FileAccess(configs, platforms, grants);
            var upload =
                    new FileUploadServiceImpl(
                            access,
                            registry,
                            infos,
                            storage,
                            tasks,
                            session.getMapper(FilePartMapper.class));
            var files = new FileServiceImpl(infos, storage, access, registry);
            var platform = new FilePlatformConfig();
            platform.setName("本地");
            platform.setKind(StorageKind.LOCAL);
            platform.setUsable(1);
            var rule = new FileConfig();
            rule.setName("默认");
            rule.setCode("docs");
            rule.setPlatformId(settings.savePlatform(platform, null));
            rule.setInstant(1);
            rule.setIsDefault(1);
            rule.setMode(Channel.SERVER);
            rule.setUsable(1);
            rule.setExtensions("txt");
            rule.setTtlSeconds(900);
            rule.setMaxBytes(100L);
            rule.setPrefix("local/");
            settings.saveConfig(rule);
            assertEquals("local", configs.selectById(rule.getId()).getPrefix());
            // 模拟早期保存过带末尾斜杠的配置，上传时不要求管理员重新保存。
            rule.setPrefix("local/");
            configs.updateById(rule);
            byte[] bytes = "abcdef".getBytes();
            var first =
                    upload.upload(
                            new Metadata(null, "a.txt", null, null, null),
                            new ByteArrayInputStream(bytes),
                            bytes.length);
            var key = storage.selectById(first.getStorageId()).getObjectKey();
            assertTrue(key.matches("1/" + rule.getId() + "/local/[0-9a-f-]{36}[.]txt"), key);
            var request =
                    new Init(
                            "docs",
                            "b.txt",
                            6,
                            first.getSha256(),
                            Mode.SERVER_MULTIPART,
                            null,
                            null,
                            false);
            var copy = upload.init(request).file();
            assertEquals(first.getStorageId(), copy.getStorageId());
            assertEquals(
                    List.of(copy, first).stream().map(FileInfo::getId).toList(),
                    files.findByIds(List.of(copy.getId(), first.getId())).stream()
                            .map(FileInfo::getId)
                            .toList());
            var filtered =
                    infos.files(
                            new Page<>(1, 20),
                            10L,
                            "a.",
                            rule.getPlatformId(),
                            FileCategory.TEXT.extensions(),
                            false);
            assertEquals(1, filtered.getTotal());
            assertEquals(FileAccessMode.PRIVATE, filtered.getRecords().getFirst().getAccessMode());
            assertEquals(
                    0, infos.files(new Page<>(1, 20), 11L, null, null, null, false).getTotal());
            var beans = new DefaultListableBeanFactory();
            var redis = mock(StringRedisTemplate.class);
            ValueOperations<String, String> values = mock(ValueOperations.class);
            when(redis.opsForValue()).thenReturn(values);
            beans.registerSingleton("redis", redis);
            var tenants = mock(FileTenantProvider.class);
            when(tenants.isUsable(1L)).thenReturn(true);
            beans.registerSingleton("tenants", tenants);
            var links =
                    new FileLinkServiceImpl(
                            files,
                            access,
                            storage,
                            infos,
                            configs,
                            registry,
                            beans.getBeanProvider(StringRedisTemplate.class),
                            beans.getBeanProvider(FileUserProvider.class),
                            beans.getBeanProvider(FileTenantProvider.class));
            assertNull(links.detail(first.getId(), false).getObjectKey());
            assertEquals(key, links.detail(first.getId(), true).getObjectKey());
            assertThrows(CommonException.class, () -> links.share(first.getId(), 86401));
            var link = links.share(first.getId(), 900);
            var ticket = link.url().substring(link.url().lastIndexOf('/') + 1);
            verify(values)
                    .set(
                            "file:read:" + ticket,
                            "1:" + first.getId(),
                            java.time.Duration.ofMinutes(15));
            assertNull(links.resolve(ticket));
            when(values.get("file:read:" + ticket)).thenReturn("1:" + first.getId());
            RequestContextHolder.setTenantId(2L);
            var local = links.resolve(ticket);
            assertEquals(2L, RequestContextHolder.getTenantId());
            assertNotNull(local);
            var partial = new ByteArrayOutputStream();
            local.reader().write(partial, 2, 2);
            assertEquals("cd", partial.toString());
            RequestContextHolder.setTenantId(1L);
            // 同一物理对象的两个逻辑文件可独立分享，切换平台策略后立即按新策略校验。
            var current = platforms.selectById(rule.getPlatformId());
            current.setAccessMode(FileAccessMode.PUBLIC);
            settings.savePlatform(current, null);
            assertNull(infos.publicCode(first.getId()));
            var permanent = links.share(first.getId(), null);
            assertNull(permanent.expireTime());
            assertEquals(permanent.url(), links.share(first.getId(), null).url());
            assertNotEquals(permanent.url(), links.share(copy.getId(), null).url());
            var code = permanent.url().substring("/public/file/access/".length());
            assertNull(links.resolvePublic("invalid"));
            RequestContextHolder.clear();
            var published = links.resolvePublic(code);
            assertNotNull(published);
            assertNull(RequestContextHolder.getTenantId());
            var content = new ByteArrayOutputStream();
            published.reader().write(content, 1, 3);
            assertEquals("bcd", content.toString());
            when(tenants.isUsable(1L)).thenReturn(false);
            assertNull(links.resolvePublic(code));
            when(tenants.isUsable(1L)).thenReturn(true);
            RequestContextHolder.setTenantId(1L);
            RequestContextHolder.setUserId(10L);
            current = platforms.selectById(rule.getPlatformId());
            current.setAccessMode(FileAccessMode.PRIVATE);
            settings.savePlatform(current, null);
            assertNull(links.resolvePublic(code));
            assertNotNull(links.resolve(ticket));
            current = platforms.selectById(rule.getPlatformId());
            current.setAccessMode(FileAccessMode.PUBLIC);
            settings.savePlatform(current, null);
            assertNotNull(links.resolvePublic(code));
            files.deleteById(first.getId());
            assertNull(links.resolvePublic(code));
            assertNull(links.resolve(ticket));
            var out = new ByteArrayOutputStream();
            files.download(copy.getId(), out, 1, 2);
            assertEquals("bc", out.toString());
            RequestContextHolder.setUserId(11L);
            var plan = upload.init(request);
            assertNotNull(plan.taskId());
            var partKey = tasks.selectById(plan.taskId()).getObjectKey();
            assertTrue(
                    partKey.matches("1/" + rule.getId() + "/local/[0-9a-f-]{36}[.]txt"), partKey);
            assertThrows(CommonException.class, () -> upload.complete(plan.taskId()));
            upload.part(plan.taskId(), 1, new ByteArrayInputStream(bytes), 6);
            assertEquals(List.of(1), upload.init(request).uploaded());
            var result = upload.complete(plan.taskId());
            assertEquals(result.getId(), upload.complete(plan.taskId()).getId());
            files.deleteByIds(List.of(result.getId()));
            assertNull(infos.selectById(result.getId()));
            RequestContextHolder.setTenantId(2L);
            assertNull(infos.selectById(copy.getId()));
            assertNull(infos.selectById(result.getId()));
            assertThrows(CommonException.class, () -> upload.init(request));
        } finally {
            registry.close();
            RequestContextHolder.clear();
        }
    }
}
