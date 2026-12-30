package io.github.yilers.upm.handler;

import cn.dev33.satoken.stp.StpUtil;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;

import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.upm.entity.*;
import io.github.yilers.upm.orgsync.OrgSyncProviderRegistry;
import io.github.yilers.upm.i18n.UpmManagementMessage;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.upm.mapper.OrgSyncLogMapper;
import io.github.yilers.upm.orgsync.OrgAccounts;
import io.github.yilers.upm.orgsync.OrgSyncProvider;
import io.github.yilers.upm.orgsync.OrgSyncProvider.*;
import io.github.yilers.upm.request.OrgSyncRequest;
import io.github.yilers.upm.request.OrgSyncRequest.*;
import io.github.yilers.upm.response.OrgSyncResponse;
import io.github.yilers.upm.response.OrgSyncResponse.*;
import io.github.yilers.upm.service.*;
import io.github.yilers.upm.support.PasswordDigest;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.exception.CommonException;

import lombok.RequiredArgsConstructor;

import org.redisson.api.RBucket;
import org.redisson.api.RedissonClient;
import org.springframework.stereotype.Component;

import tools.jackson.databind.json.JsonMapper;

import java.time.Duration;
import java.util.*;

/** 组织同步预览与授权。预览仅供同租户、同一操作者确认一次。 */
@Component
@RequiredArgsConstructor
public class OrgSyncHandler {
    private static final Duration PREVIEW_TTL = Duration.ofMinutes(10);
    private final ThirdAuthConfigService configService;
    private final TenantService tenantService;
    private final RoleService roleService;
    private final DeptService deptService;
    private final UserService userService;
    private final CommonHandler commonHandler;
    private final OrgSyncProviderRegistry providerRegistry;
    private final OrgSyncWriter writer;
    private final OrgSyncRunner runner;
    private final OrgSyncLogMapper logMapper;
    private final RedissonClient redis;
    // 内部快照使用原始数值，避免 HTTP 长整型、脱敏及国际化序列化影响重放。
    private static final JsonMapper JSON = JsonMapper.builder().build();

    enum Action {
        ADD, UPDATE, SKIP, CONFLICT;

        boolean skipped() {
            return this == SKIP || this == CONFLICT;
        }
    }

    record Entry(
            Member member, Long localId, String account, Action action, String mainDepartment) {}

    record Snapshot(
            Integer version, Options options, List<Department> departments, List<Entry> entries) {}

    private ThirdAuthConfig config(String platform, boolean enabled) {
        if (commonHandler.findDataScopeByUserId(StpUtil.getLoginIdAsLong(), null) != null)
            throw new CommonException(UpmManagementMessage.DATA_FORBIDDEN);
        providerRegistry.get(platform);
        ThirdAuthConfig cfg = configService.findByPlatform(platform);
        if (cfg == null
                || !CommonConst.YES.equals(cfg.getOperable())
                || enabled
                        && (!CommonConst.YES.equals(cfg.getUsable())
                                || !CommonConst.YES.equals(cfg.getSyncEnabled())
                                || cfg.getExternalOrgId() == null
                                || cfg.getExternalOrgId().isBlank()))
            throw new CommonException(UpmMessage.SYNC_CONFIG);
        return cfg;
    }

    public OrgSyncResponse settings(String platform) {
        ThirdAuthConfig cfg = config(platform, false);
        var parents =
                deptService.findAllByByUsable(CommonConst.YES).stream()
                        .map(
                                d ->
                                        new Item(
                                                d.getId().toString(),
                                                d.getDeptName() + " (" + d.getDeptCode() + ")"))
                        .toList();
        var roles =
                roleService
                        .list(Wrappers.<Role>lambdaQuery().eq(Role::getUsable, CommonConst.YES))
                        .stream()
                        .filter(role -> !OrgSyncWriter.admin(role))
                        .map(r -> new Item(r.getId().toString(), r.getRoleName()))
                        .toList();
        Options options =
                cfg.getSyncConfig() == null
                        ? null
                        : JSON.readValue(cfg.getSyncConfig(), Options.class);
        return new OrgSyncResponse(
                cfg.getExternalOrgId(),
                CommonConst.YES.equals(cfg.getSyncEnabled()),
                cfg.getVersion(),
                options,
                parents,
                roles);
    }

    public String organization(String platform) {
        ThirdAuthConfig cfg = config(platform, false);
        return providerRegistry.get(platform).organization(cfg)
                .orElseThrow(() -> new CommonException(UpmMessage.SYNC_CONFIG));
    }

    public void configure(String platform, Settings settings) {
        ThirdAuthConfig cfg = config(platform, false);
        String org = settings.externalOrgId().strip();
        if (!org.matches("[a-zA-Z0-9_.-]+")
                || cfg.getExternalOrgId() != null && !org.equals(cfg.getExternalOrgId()))
            throw new CommonException(UpmMessage.SYNC_CONFIG);
        // 首次关联和启用时都核对企业归属，已关联应用停用时无需访问外部接口。
        if ((cfg.getExternalOrgId() == null || settings.enabled())
                && providerRegistry.get(platform).organization(cfg)
                        .filter(actual -> !actual.equals(org)).isPresent()) {
            throw new CommonException(UpmMessage.SYNC_CONFIG);
        }
        cfg.setVersion(settings.version());
        cfg.setExternalOrgId(org);
        cfg.setSyncEnabled(settings.enabled() ? CommonConst.YES : CommonConst.NO);
        if (!configService.updateById(cfg)) throw new CommonException(UpmMessage.SYNC_STALE);
    }

    public List<Department> departments(String platform) {
        ThirdAuthConfig cfg = config(platform, true);
        return providerRegistry.get(platform).departments(cfg);
    }

    /** 外部部门按父级在前返回，逐层展开子树。失效的选择不能回退成全量。 */
    static List<Department> select(List<Department> all, List<String> ids) {
        Set<String> selected = new HashSet<>();
        List<Department> result = new ArrayList<>();
        for (Department dept : all) {
            if (ids.isEmpty() || ids.contains(dept.id()) || selected.contains(dept.parentId())) {
                selected.add(dept.id());
                result.add(dept);
            }
        }
        if (result.isEmpty() || !selected.containsAll(ids))
            throw new CommonException(UpmMessage.SYNC_OPTIONS);
        return result;
    }

    private RBucket<String> bucket(String platform, String id) {
        return redis.getBucket(
                CommonConst.ORG_SYNC_PREVIEW + platform + ":"
                        + RequestContextHolder.getTenantId()
                        + ":"
                        + StpUtil.getLoginIdAsLong()
                        + ":"
                        + id);
    }

    public Preview preview(String platform, Options options) {
        ThirdAuthConfig cfg = config(platform, true);
        runner.validate(options);
        OrgSyncProvider provider = providerRegistry.get(platform);
        List<Department> departments = select(provider.departments(cfg), options.departments());
        List<Entry> entries = new ArrayList<>();
        Set<String> accounts = new HashSet<>();
        String domain = tenantService.getById(cfg.getTenantId()).getCode();
        List<Row> rows = new ArrayList<>();
        for (Member member : provider.members(cfg, departments)) {
            String account = null;
            Long id = null;
            Action action = Action.CONFLICT;
            try {
                id = writer.identity(cfg, member);
                if (id == null) {
                    account =
                            OrgAccounts.generate(
                                    member,
                                    options.rule(),
                                    domain,
                                    name ->
                                            accounts.contains(name)
                                                    || userService.findByAccount(name) != null);
                    if (account != null) {
                        accounts.add(account);
                        action = Action.ADD;
                    }
                } else {
                    User user = userService.getById(id);
                    account = user.getAccount();
                    action =
                            options.mode() == Mode.INSERT_ONLY
                                            || !CommonConst.YES.equals(user.getUsable())
                                    ? Action.SKIP
                                    : Action.UPDATE;
                }
            } catch (IllegalStateException | CommonException conflict) {
                // 保留冲突行供管理员核对。数据库异常不应被归为冲突。
                action = Action.CONFLICT;
            }
            String main =
                    member.departments().size() == 1
                            ? member.departments().getFirst()
                            : member.departments().contains(member.mainDepartment())
                                    ? member.mainDepartment()
                                    : null;
            entries.add(new Entry(member, id, account, action, main));
            rows.add(
                    new Row(
                            member.externalId(),
                            member.name(),
                            account,
                            action.name(),
                            member.departments(),
                            main));
        }
        String id = UUID.randomUUID().toString();
        bucket(platform, id)
                .set(
                        JSON.writeValueAsString(
                                new Snapshot(cfg.getVersion(), options, departments, entries)),
                        PREVIEW_TTL);
        return new Preview(id, departments.size(), rows);
    }

    public Long execute(String platform, OrgSyncRequest request) {
        ThirdAuthConfig cfg = config(platform, true);
        RBucket<String> preview = bucket(platform, request.previewId());
        String raw = preview.get();
        if (raw == null) throw new CommonException(UpmMessage.SYNC_STALE);
        Snapshot snapshot = JSON.readValue(raw, Snapshot.class);
        if (!Objects.equals(snapshot.version(), cfg.getVersion()))
            throw new CommonException(UpmMessage.SYNC_STALE);
        runner.validate(snapshot.options());
        Set<String> skipped = request.skipped() == null ? Set.of() : request.skipped();
        Map<String, String> choices =
                request.mainDepartments() == null ? Map.of() : request.mainDepartments();
        for (Entry entry : snapshot.entries()) {
            if (skipped.contains(entry.member().externalId())
                    || entry.action().skipped()) continue;
            if (!entry.member()
                    .departments()
                    .contains(choices.getOrDefault(entry.member().externalId(), entry.mainDepartment())))
                throw new CommonException(UpmMessage.SYNC_OPTIONS);
        }
        String pwd = request.password();
        if (pwd == null || pwd.isEmpty()) pwd = CommonConst.INIT_PWD;
        if (pwd.isBlank() || pwd.length() < 8) throw new CommonException(UpmMessage.SYNC_OPTIONS);
        if (!raw.equals(preview.getAndDelete())) throw new CommonException(UpmMessage.SYNC_STALE);
        return runner.start(
                cfg,
                snapshot,
                skipped,
                choices,
                PasswordDigest.sm3(pwd),
                JSON.writeValueAsString(snapshot.options()));
    }

    public List<OrgSyncLog> history(String platform) {
        ThirdAuthConfig cfg = config(platform, false);
        return logMapper.selectList(
                new com.baomidou.mybatisplus.extension.plugins.pagination.Page<>(1, 20, false),
                Wrappers.<OrgSyncLog>lambdaQuery()
                        .eq(OrgSyncLog::getPlatform, cfg.getPlatform())
                        .orderByDesc(OrgSyncLog::getId));
    }
}
