package io.github.yilers.upm.handler;

import cn.dev33.satoken.stp.StpUtil;
import cn.hutool.v7.core.bean.BeanUtil;
import cn.hutool.v7.crypto.digest.BCrypt;
import cn.hutool.v7.extra.spring.cglib.CglibUtil;
import cn.hutool.v7.json.JSONUtil;
import com.baomidou.mybatisplus.core.toolkit.IdWorker;
import io.github.yilers.api.permission.row.RowScope;
import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.core.enums.UserTypeEnum;
import io.github.yilers.upm.entity.*;
import io.github.yilers.upm.permission.UpmRowPermissionProvider;
import io.github.yilers.upm.request.TenantRequest;
import io.github.yilers.upm.service.*;
import io.github.yilers.upm.i18n.UpmManagementMessage;
import io.github.yilers.upm.support.PasswordDigest;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.web.i18n.CommonMessage;
import io.github.yilers.web.permission.row.RowPermissionService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import io.github.yilers.web.context.RequestContextHolder;

import java.util.*;
import java.util.stream.Collectors;

/**
 * 处理循环引用问题的
 * @author zhanghui
 * @since 2025/6/6 上午9:13
 */

@Slf4j
@Component
@RequiredArgsConstructor
public class CommonHandler {
    private final UserService userService;
    private final DeptService deptService;
    private final RowPermissionService rowPermissionService;
    private final UpmRowPermissionProvider upmRowPermissionProvider;
    private final UserRoleService userRoleService;
    private final PermissionService permissionService;
    private final TenantService tenantService;
    private final RoleService roleService;
    private final DeviceService deviceService;
    private final RolePermissionService rolePermissionService;
    private final ApplicationService applicationService;
    private final ThirdAuthConfigService thirdAuthConfigService;
    private final TenantLoginPolicyHandler tenantLoginPolicyHandler;
    private final TenantAccessHandler tenantAccessHandler;
    private final FieldService fieldService;

    public List<Dept> currentDept() {
        long userId = StpUtil.getLoginIdAsLong();
        var scope = rowPermissionService.getPermission(userId);
        return switch (scope.kind()) {
            case ALL -> deptService.list();
            case SELF -> Collections.singletonList(deptService.getById(userService.findById(userId).getDeptId()));
            case DEPARTMENTS -> deptService.findByIdList(List.copyOf(scope.departmentIds()));
            case NONE -> List.of();
        };
    }

    /** 保留已有 UPM 调用方的数据范围返回格式。 */
    public List<Long> findDataScopeByUserId(Long userId, String resourceCode) {
        return legacyDepartmentIds(rowPermissionService.getPermission(userId, resourceCode));
    }

    /** SSO 已有客户端仍使用原有数据范围表示。 */
    public List<Long> judgeDataScope(Long userId, List<Role> roleList) {
        return legacyDepartmentIds(upmRowPermissionProvider.resolveRoles(userId, roleList));
    }

    private List<Long> legacyDepartmentIds(RowScope scope) {
        return switch (scope.kind()) {
            case ALL -> null;
            case SELF -> List.of(-1L);
            case DEPARTMENTS -> scope.departmentIds().stream().sorted().toList();
            case NONE -> List.of();
        };
    }

    @Transactional(rollbackFor = Exception.class)
    public void addTenant(TenantRequest dto) {
        tenantAccessHandler.checkPlatformAdministrator();
        log.info("添加租户:{}", JSONUtil.toJsonStr(dto));
        Tenant tenant = tenantService.findByCode(dto.getCode());
        if (tenant != null) {
            throw new CommonException(UpmManagementMessage.TENANT_CODE_EXISTS);
        }
        Tenant copy = CglibUtil.copy(dto, Tenant.class);
        copy.setOperable(CommonConst.YES);
        copy.setId(null);
        copy.setVersion(1);
        if (!tenantService.save(copy) || copy.getId() == null) {
            throw new CommonException(UpmManagementMessage.TENANT_CREATE_FAILED);
        }
        Long tenantId = copy.getId();
        tenantLoginPolicyHandler.createDefault(tenantId);
        Long previousTenantId = RequestContextHolder.getTenantId();
        try {
            // 新租户始终以租户1为模板，复制后独立维护。
            RequestContextHolder.setTenantId(CommonConst.PLATFORM_TENANT_ID);
            initDevice(copy);
            Dept dept = initDept(copy);
            Map<Long, Long> applicationIdMap = initApplication(tenantId);
            initThirdAuthConfig(tenantId);
            initTenantAdmin(tenantId, copy, dept, applicationIdMap);
            // 新租户记录由当前事务新建并持有行锁，外部同步需等待提交，不会与复制并发插入。
            // 模板必须保持资源字段唯一；发现重复时回滚创建，避免把错误目录带入新租户。
            Set<String> fieldKeys = new HashSet<>();
            for (var source : fieldService.list()) {
                if (!fieldKeys.add(source.getResourceCode() + ":" + source.getFieldCode())) {
                    throw new CommonException(CommonMessage.FIELD_CONFIG_INVALID);
                }
                var field = BeanUtil.copyProperties(source, io.github.yilers.upm.entity.Field.class);
                field.setId(null);
                field.setTenantId(tenantId);
                field.setVersion(1);
                field.setCreateId(null);
                field.setCreateTime(null);
                field.setUpdateTime(null);
                if (!fieldService.save(field)) {
                    throw new CommonException(CommonMessage.SAVE_FAILED);
                }
            }
        } finally {
            RequestContextHolder.setTenantId(previousTenantId);
        }
    }

    private Map<Long, Long> initApplication(Long tenantId) {
        Map<Long, Long> applicationIdMap = new HashMap<>();
        for (Application source : applicationService.list()) {
            Application application = BeanUtil.copyProperties(source, Application.class);
            application.setId(null);
            application.setTenantId(tenantId);
            application.setVersion(1);
            application.setCreateId(null);
            application.setCreateTime(null);
            application.setUpdateTime(null);
            // SSO 客户端凭据属于租户自身，复制模板时不得携带。
            application.setSsoEnabled(CommonConst.NO);
            application.setSsoSecret(null);
            application.setRedirectUris(null);
            application.setSsoPushUrl(null);
            application.setSecretUpdateTime(null);
            applicationService.save(application);
            applicationIdMap.put(source.getId(), application.getId());
        }
        return applicationIdMap;
    }

    /**
     * 复制模板租户的第三方认证平台占位配置。
     *
     * <p>第三方应用凭据属于租户自身，Client ID、Client Secret、回调地址和授权范围都不能跨租户复制。
     * 新租户得到停用的配置占位后，需要自行填写并启用。</p>
     */
    private void initThirdAuthConfig(Long tenantId) {
        for (ThirdAuthConfig source : thirdAuthConfigService.list()) {
            ThirdAuthConfig config = BeanUtil.copyProperties(source, ThirdAuthConfig.class);
            config.setId(null);
            config.setTenantId(tenantId);
            config.setClientId(null);
            config.setClientSecret(null);
            config.setRedirectUri(null);
            config.setScopes(null);
            config.setUsable(CommonConst.NO);
            config.setVersion(1);
            config.setCreateId(null);
            config.setCreateTime(null);
            config.setUpdateTime(null);
            thirdAuthConfigService.save(config);
        }
    }

    private void initTenantAdmin(Long tenantId, Tenant tenant, Dept dept, Map<Long, Long> applicationIdMap) {
        log.info("初始化租户管理员");
        Role tenantRole = roleService.findByRoleCode(CommonConst.TENANT_ADMIN_ROLE_CODE);
        List<Permission> tenantPermissionList = rolePermissionService.findPermissionListByRoleId(tenantRole.getId());
        List<Permission> newAllList = new ArrayList<>();
        List<Permission> newTenantList = new ArrayList<>();
        Map<Long, Permission> newPermissionMap = new HashMap<>();
        Set<Long> tenantPermIds = tenantPermissionList.stream().map(Permission::getId).collect(Collectors.toSet());
        // 菜单复制不依赖角色授权，停用菜单和未授权菜单也要保留。
        List<Permission> templatePermissions = permissionService.list();
        // 第一步：复制数据，生成新ID，构建映射
        for (Permission oldPerm : templatePermissions) {
            Permission newPerm = BeanUtil.copyProperties(oldPerm, Permission.class);
            newPerm.setTenantId(tenantId);
            newPerm.setSourceId(oldPerm.getId());
            Long appId = applicationIdMap.get(oldPerm.getAppId());
            if (appId == null) {
                throw new CommonException(UpmManagementMessage.TENANT_TEMPLATE_APP_MISSING);
            }
            newPerm.setAppId(appId);
            newPerm.setVersion(1);
            newPerm.setCreateId(null);
            newPerm.setCreateTime(null);
            newPerm.setUpdateTime(null);
            // 提前生成ID，后续可以在批量保存前重建完整的父子关系。
            newPerm.setId(IdWorker.getId());
            // parentId 先暂时保留为旧ID，后面再统一更新
            newPermissionMap.put(oldPerm.getId(), newPerm);
        }
        // 第二步：修正 parentId
        for (Permission oldPerm : templatePermissions) {
            Permission newPerm = newPermissionMap.get(oldPerm.getId());
            Long oldParentId = oldPerm.getParentId();
            if (oldParentId != null && newPermissionMap.containsKey(oldParentId)) {
                // 设置为新 parentId
                newPerm.setParentId(newPermissionMap.get(oldParentId).getId());
            } else if (oldParentId == null || oldParentId == 0L) {
                // 原本是顶级节点
                newPerm.setParentId(0L);
            } else {
                throw new CommonException(UpmManagementMessage.SYNC_TEMPLATE_PARENT_MISSING);
            }
            newAllList.add(newPerm);
            if (tenantPermIds.contains(oldPerm.getId())) {
                newTenantList.add(newPerm);
            }
        }
        permissionService.saveBatch(newAllList);
        Role newTenantRole = new Role();
        BeanUtil.copyProperties(tenantRole, newTenantRole);
        newTenantRole.setTenantId(tenantId);
        newTenantRole.setId(null);
        newTenantRole.setVersion(1);
        roleService.save(newTenantRole);
        List<RolePermission> tenantCollect = newTenantList.stream().map(item -> {
            RolePermission rolePermission = new RolePermission();
            rolePermission.setRoleId(newTenantRole.getId());
            rolePermission.setPermissionId(item.getId());
            rolePermission.setTenantId(tenantId);
            rolePermission.setDevice(item.getDevice());
            return rolePermission;
        }).collect(Collectors.toList());
        rolePermissionService.saveBatch(tenantCollect);
        // 创建人
        String tenantName = "租户管理员";
        User tenantUser = new User();
        tenantUser.setTenantId(tenantId);
        tenantUser.setAccount("admin@" + tenant.getCode());
        tenantUser.setName(tenantName);
        tenantUser.setPassword(BCrypt.hashpw(PasswordDigest.sm3(CommonConst.INIT_PWD)));
        tenantUser.setUsable(CommonConst.YES);
        tenantUser.setUserType(UserTypeEnum.ADMIN.getCode());
        tenantUser.setDeptId(dept.getId());
        tenantUser.setOperable(CommonConst.NO);
        tenantUser.setGender(CommonConst.YES);
        tenantUser.setNickname(tenantName);
        tenantUser.setTenantId(tenantId);
        tenantUser.setVersion(1);
        tenantUser.setExpand(UserExpandHelper.setInitPwd(tenantUser.getExpand(), true));
        userService.save(tenantUser);
        // 添加角色用户关联
        UserRole tenantUserRole = new UserRole();
        tenantUserRole.setUserId(tenantUser.getId());
        tenantUserRole.setRoleId(newTenantRole.getId());
        tenantUserRole.setTenantId(tenantId);
        userRoleService.save(tenantUserRole);
    }

    private Dept initDept(Tenant copy) {
        log.info("初始化部门信息");
        Dept dept = new Dept();
        dept.setTenantId(copy.getId());
        dept.setDeptCode(copy.getCode());
        dept.setDeptName(copy.getName());
        dept.setDeptDeep(1);
        dept.setSortNumber(1);
        dept.setParentId(0L);
        dept.setOperable(CommonConst.YES);
        dept.setUsable(CommonConst.YES);
        deptService.save(dept);
        return dept;
    }

    private void initDevice(Tenant copy) {
        log.info("初始化设备信息");
        // 创建租户的设备端
        for (Device source : deviceService.list()) {
            Device device = BeanUtil.copyProperties(source, Device.class);
            device.setId(null);
            device.setTenantId(copy.getId());
            device.setVersion(1);
            device.setCreateTime(null);
            device.setUpdateTime(null);
            deviceService.save(device);
        }
    }

}
