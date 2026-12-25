package io.github.yilers.upm.handler;

import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.upm.entity.*;
import io.github.yilers.upm.handler.OrgSyncHandler.*;
import io.github.yilers.upm.handler.OrgSyncWriter.Change;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.upm.mapper.OrgSyncLogMapper;
import io.github.yilers.upm.orgsync.OrgSyncProvider.Department;
import io.github.yilers.upm.request.OrgSyncRequest.Options;
import io.github.yilers.upm.service.*;
import io.github.yilers.web.context.RequestContextHolder;
import io.github.yilers.web.exception.CommonException;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

import org.redisson.api.RedissonClient;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.ThreadPoolExecutor;

/** 后台执行只使用服务端快照，按租户互斥。进程中断后重新预览可安全跳过已有映射。 */
@Slf4j
@Component
@RequiredArgsConstructor
public class OrgSyncRunner {
    private enum Status {
        PENDING, RUNNING, SUCCESS, PARTIAL_SUCCESS, FAILED
    }

    private static final int PROGRESS_INTERVAL = 20;
    private static final int MAX_ERRORS = 20;
    private final ThreadPoolExecutor commonExecutor;
    private final RedissonClient redis;
    private final OrgSyncWriter writer;
    private final OrgSyncLogMapper logMapper;
    private final DeptService deptService;
    private final RoleService roleService;
    private final ThirdAuthConfigService configService;

    void validate(Options options) {
        Dept parent = deptService.getById(options.parentId());
        if (parent == null || !CommonConst.YES.equals(parent.getUsable()))
            throw new CommonException(UpmMessage.SYNC_OPTIONS);
        if (!options.roles().isEmpty()) {
            var roles = roleService.listByIds(options.roles());
            if (roles.size() != options.roles().size()
                    || roles.stream()
                            .anyMatch(
                                    r ->
                                            OrgSyncWriter.admin(r)
                                                    || !CommonConst.YES.equals(r.getUsable())))
                throw new CommonException(UpmMessage.SYNC_OPTIONS);
        }
    }

    Long start(
            ThirdAuthConfig cfg,
            Snapshot snapshot,
            Set<String> skipped,
            Map<String, String> choices,
            String password,
            String options) {
        OrgSyncLog batch = new OrgSyncLog();
        batch.setTenantId(cfg.getTenantId());
        batch.setPlatform(cfg.getPlatform());
        batch.setExternalOrgId(cfg.getExternalOrgId());
        batch.setCreateId(RequestContextHolder.getUserId());
        batch.setCreateTime(LocalDateTime.now());
        batch.setUpdateTime(batch.getCreateTime());
        batch.setStatus(Status.PENDING.name());
        batch.setTriggerType("MANUAL");
        batch.setSyncMode(snapshot.options().mode().name());
        batch.setSyncConfig(options);
        batch.setTotalCount(snapshot.departments().size() + snapshot.entries().size());
        batch.setProcessedCount(0);
        batch.setDeptAddCount(0);
        batch.setDeptUpdateCount(0);
        batch.setUserAddCount(0);
        batch.setUserUpdateCount(0);
        batch.setFailCount(0);
        batch.setSkipCount(0);
        logMapper.insert(batch);
        try {
            commonExecutor.execute(() -> run(batch, cfg, snapshot, skipped, choices, password));
        } catch (RuntimeException ex) {
            finish(batch, Status.FAILED, "任务提交失败");
            throw new CommonException(UpmMessage.SYNC_BUSY);
        }
        return batch.getId();
    }

    private void run(
            OrgSyncLog batch,
            ThirdAuthConfig cfg,
            Snapshot snapshot,
            Set<String> skipped,
            Map<String, String> choices,
            String password) {
        var previous = RequestContextHolder.getContext();
        RequestContextHolder.clear();
        RequestContextHolder.setTenantId(batch.getTenantId());
        RequestContextHolder.setUserId(batch.getCreateId());
        try {
            var lock = redis.getLock(CommonConst.ORG_SYNC_LOCK + batch.getTenantId());
            if (!lock.tryLock()) {
                finish(batch, Status.FAILED, "同租户已有同步任务");
                return;
            }
            try {
                validate(snapshot.options());
                // 乐观锁同时拒绝过期预览和重复提交。只保存选项，不持久化密码或人员快照。
                ThirdAuthConfig patch = new ThirdAuthConfig();
                patch.setId(cfg.getId());
                patch.setVersion(snapshot.version());
                patch.setSyncConfig(batch.getSyncConfig());
                if (!configService.updateById(patch))
                    throw new CommonException(UpmMessage.SYNC_STALE);
                batch.setStatus(Status.RUNNING.name());
                batch.setStartTime(LocalDateTime.now());
                save(batch);
                process(batch, cfg, snapshot, skipped, choices, password);
            } finally {
                lock.unlock();
            }
        } catch (RuntimeException ex) {
            log.warn("组织同步批次执行异常，批次={}，异常类型={}", batch.getId(), ex.getClass().getSimpleName());
            finish(batch, Status.FAILED, "配置已变更或任务异常，请重新预览");
        } finally {
            RequestContextHolder.clear();
            if (previous != null) RequestContextHolder.setContext(previous);
        }
    }

    private void process(
            OrgSyncLog batch,
            ThirdAuthConfig cfg,
            Snapshot plan,
            Set<String> skipped,
            Map<String, String> choices,
            String password) {
        Map<String, Long> departments = new HashMap<>();
        List<String> errors = new ArrayList<>();
        for (Department source : plan.departments()) {
            try {
                Long parent =
                        departments.getOrDefault(source.parentId(), plan.options().parentId());
                if (parent == null) throw new IllegalStateException("父部门同步失败");
                var result = writer.department(cfg, source, parent, plan.options().mode());
                departments.put(source.id(), result.id());
                count(batch, result.change(), true);
            } catch (RuntimeException ex) {
                departments.put(source.id(), null);
                failure(batch, errors, "部门 " + source.name(), ex);
            }
            progress(batch);
        }
        for (Entry entry : plan.entries()) {
            String id = entry.member().externalId();
            try {
                if (skipped.contains(id)
                        || entry.action().skipped()) {
                    count(batch, Change.SKIP, false);
                } else {
                    Long dept = departments.get(choices.getOrDefault(id, entry.mainDepartment()));
                    count(
                            batch,
                            writer.employee(
                                    cfg,
                                    entry.member(),
                                    dept,
                                    plan.options(),
                                    entry.localId(),
                                    entry.account(),
                                    password),
                            false);
                }
            } catch (RuntimeException ex) {
                failure(batch, errors, "员工 " + entry.member().name(), ex);
            }
            progress(batch);
        }
        Status status =
                batch.getFailCount() == 0
                        ? Status.SUCCESS
                        : batch.getFailCount().equals(batch.getTotalCount())
                                ? Status.FAILED
                                : Status.PARTIAL_SUCCESS;
        finish(batch, status, String.join("；", errors));
    }

    private void failure(
            OrgSyncLog batch, List<String> errors, String item, RuntimeException cause) {
        batch.setFailCount(batch.getFailCount() + 1);
        if (errors.size() < MAX_ERRORS) errors.add(item + " 同步失败");
        log.warn(
                "组织同步单项失败，批次={}，序号={}，异常类型={}",
                batch.getId(),
                batch.getProcessedCount() + 1,
                cause.getClass().getSimpleName());
    }

    private void count(OrgSyncLog batch, Change change, boolean department) {
        switch (change) {
            case SKIP -> batch.setSkipCount(batch.getSkipCount() + 1);
            case ADD -> {
                if (department) batch.setDeptAddCount(batch.getDeptAddCount() + 1);
                else batch.setUserAddCount(batch.getUserAddCount() + 1);
            }
            case UPDATE -> {
                if (department) batch.setDeptUpdateCount(batch.getDeptUpdateCount() + 1);
                else batch.setUserUpdateCount(batch.getUserUpdateCount() + 1);
            }
        }
    }

    private void progress(OrgSyncLog batch) {
        batch.setProcessedCount(batch.getProcessedCount() + 1);
        if (batch.getProcessedCount() % PROGRESS_INTERVAL == 0) save(batch);
    }

    private void finish(OrgSyncLog batch, Status status, String error) {
        batch.setStatus(status.name());
        batch.setEndTime(LocalDateTime.now());
        batch.setErrorMessage(error);
        save(batch);
    }

    private void save(OrgSyncLog batch) {
        batch.setUpdateTime(LocalDateTime.now());
        logMapper.updateById(batch);
    }
}
