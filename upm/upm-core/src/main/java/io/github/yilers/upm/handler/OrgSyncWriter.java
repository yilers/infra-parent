package io.github.yilers.upm.handler;

import cn.hutool.v7.crypto.digest.BCrypt;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;

import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.core.enums.UserTypeEnum;
import io.github.yilers.upm.entity.*;
import io.github.yilers.upm.mapper.OrgSyncMappingMapper;
import io.github.yilers.upm.orgsync.OrgSyncProvider.Department;
import io.github.yilers.upm.orgsync.OrgSyncProvider.Member;
import io.github.yilers.upm.request.OrgSyncRequest.Mode;
import io.github.yilers.upm.request.OrgSyncRequest.Options;
import io.github.yilers.upm.thirdauth.ThirdAuthIdentityResolver;
import io.github.yilers.upm.service.*;
import io.github.yilers.web.context.RequestContextHolder;

import lombok.RequiredArgsConstructor;

import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.*;

/** 每个部门或员工单独提交。映射、角色、账号与第三方身份必须在同一事务落库。 */
@Component
@RequiredArgsConstructor
public class OrgSyncWriter {
    private final OrgSyncMappingMapper mappingMapper;
    private final DeptService deptService;
    private final UserService userService;
    private final UserRoleService userRoleService;
    private final UserThirdService userThirdService;
    private final ThirdAuthIdentityResolver identityResolver;

    enum Resource {
        DEPT,
        USER
    }

    enum Change {
        ADD,
        UPDATE,
        SKIP
    }

    record DepartmentResult(Long id, Change change) {}

    OrgSyncMapping mapping(ThirdAuthConfig config, Resource resource, String externalId) {
        return mappingMapper.selectOne(
                Wrappers.<OrgSyncMapping>lambdaQuery()
                        .eq(OrgSyncMapping::getPlatform, config.getPlatform())
                        .eq(OrgSyncMapping::getExternalOrgId, config.getExternalOrgId())
                        .eq(OrgSyncMapping::getResourceType, resource.name())
                        .eq(OrgSyncMapping::getExternalId, externalId));
    }

    private void remember(
            ThirdAuthConfig config,
            Resource resource,
            String externalId,
            Long localId,
            OrgSyncMapping mapping) {
        LocalDateTime now = LocalDateTime.now();
        if (mapping != null) {
            mapping.setUpdateTime(now);
            mapping.setLastSyncTime(now);
            require(mappingMapper.updateById(mapping) == 1);
            return;
        }
        OrgSyncMapping record = new OrgSyncMapping();
        record.setTenantId(RequestContextHolder.getTenantId());
        record.setPlatform(config.getPlatform());
        record.setExternalOrgId(config.getExternalOrgId());
        record.setResourceType(resource.name());
        record.setExternalId(externalId);
        record.setLocalId(localId);
        record.setCreateTime(now);
        record.setUpdateTime(now);
        record.setLastSyncTime(now);
        require(mappingMapper.insert(record) == 1);
    }

    @Transactional(rollbackFor = Exception.class)
    public DepartmentResult department(
            ThirdAuthConfig config, Department source, Long parentId, Mode mode) {
        Dept parent = deptService.getById(parentId);
        require(parent != null && CommonConst.YES.equals(parent.getUsable()));
        OrgSyncMapping mapping = mapping(config, Resource.DEPT, source.id());
        Dept dept;
        Change change;
        if (mapping == null) {
            dept = new Dept();
            dept.setCreateId(RequestContextHolder.getUserId());
            dept.setDeptName(source.name());
            dept.setDeptCode("ORG" + com.baomidou.mybatisplus.core.toolkit.IdWorker.getIdStr());
            dept.setParentId(parentId);
            dept.setDeptDeep(parent.getDeptDeep() + 1);
            dept.setSortNumber(1);
            dept.setUsable(CommonConst.YES);
            dept.setOperable(CommonConst.YES);
            dept.setVersion(1);
            require(deptService.save(dept));
            change = Change.ADD;
        } else {
            dept = deptService.getById(mapping.getLocalId());
            require(dept != null && CommonConst.YES.equals(dept.getUsable()));
            // 同步不自动迁移整棵本地子树。仅选择子部门时也保留原挂载位置。
            change = Change.SKIP;
            if (mode == Mode.INSERT_UPDATE && !source.name().equals(dept.getDeptName())) {
                require(CommonConst.YES.equals(dept.getOperable()));
                dept.setDeptName(source.name());
                require(deptService.updateById(dept));
                deptService.cleanCache(dept.getId());
                change = Change.UPDATE;
            }
        }
        remember(config, Resource.DEPT, source.id(), dept.getId(), mapping);
        return new DepartmentResult(dept.getId(), change);
    }

    /** 同名、邮箱和手机号都不是登录凭据。只有平台身份标识可以关联已有用户。 */
    Long identity(ThirdAuthConfig config, Member person) {
        OrgSyncMapping mapping = mapping(config, Resource.USER, person.externalId());
        UserThird binding =
                identityResolver.resolve(config.getPlatform(), person.openId(), person.unionId());
        if (mapping != null) {
            // 个人解绑后不能因再次同步而偷偷恢复登录。
            require(binding != null && mapping.getLocalId().equals(binding.getUserId()));
        }
        if (binding == null) {
            var query = Wrappers.<User>lambdaQuery();
            if (!person.mobile().isBlank() || !person.email().isBlank()) {
                query.and(
                        q ->
                                q.eq(!person.mobile().isBlank(), User::getPhone, person.mobile())
                                        .or()
                                        .eq(
                                                !person.email().isBlank(),
                                                User::getEmail,
                                                person.email()));
                require(!userService.exists(query));
            }
            return null;
        }
        User user = userService.getById(binding.getUserId());
        require(
                user != null
                        && CommonConst.YES.equals(user.getOperable())
                        && !user.getId().equals(RequestContextHolder.getUserId()));
        for (Role role : userRoleService.findRoleListByUserId(user.getId())) require(!admin(role));
        return user.getId();
    }

    static boolean admin(Role role) {
        return CommonConst.PLATFORM_ADMIN_ROLE_CODE.equals(role.getRoleCode())
                || CommonConst.TENANT_ADMIN_ROLE_CODE.equals(role.getRoleCode());
    }

    @Transactional(rollbackFor = Exception.class)
    public Change employee(
            ThirdAuthConfig config,
            Member person,
            Long deptId,
            Options options,
            Long expectedId,
            String account,
            String password) {
        require(deptId != null && Objects.equals(expectedId, identity(config, person)));
        OrgSyncMapping mapping = mapping(config, Resource.USER, person.externalId());
        User user;
        Change change;
        if (expectedId == null) {
            require(account != null && userService.findByAccount(account) == null);
            user = new User();
            user.setCreateId(RequestContextHolder.getUserId());
            user.setAccount(account);
            user.setNickname(person.name());
            user.setName(person.name());
            user.setDeptId(deptId);
            user.setPhone(person.mobile());
            user.setEmail(person.email());
            user.setUserType(UserTypeEnum.ADMIN.getCode());
            user.setUsable(CommonConst.YES);
            user.setOperable(CommonConst.YES);
            user.setVersion(1);
            user.setPassword(BCrypt.hashpw(password));
            user.setExpand(UserExpandHelper.setInitPwd(null, true));
            require(userService.save(user));
            userRoleService.saveUserRoleRelation(user.getId(), options.roles());
            UserThird binding = new UserThird();
            binding.setUserId(user.getId());
            binding.setTenantId(config.getTenantId());
            binding.setPlatform(config.getPlatform());
            binding.setOpenId(person.openId());
            binding.setUnionId(person.unionId());
            require(userThirdService.save(binding));
            change = Change.ADD;
        } else {
            user = userService.getById(expectedId);
            change = Change.SKIP;
            if (options.mode() == Mode.INSERT_UPDATE
                    && CommonConst.YES.equals(user.getUsable())
                    && (!Objects.equals(deptId, user.getDeptId())
                            || !Objects.equals(person.name(), user.getName()))) {
                // 保留本地角色、状态、联系方式、密码和用户自定义昵称。
                User patch = new User();
                patch.setId(user.getId());
                patch.setVersion(user.getVersion());
                patch.setName(person.name());
                patch.setDeptId(deptId);
                require(userService.updateById(patch));
                userService.cleanCache(user.getId());
                change = Change.UPDATE;
            }
        }
        remember(config, Resource.USER, person.externalId(), user.getId(), mapping);
        return change;
    }

    private static void require(boolean valid) {
        if (!valid) throw new IllegalStateException("组织映射或账号冲突");
    }
}
