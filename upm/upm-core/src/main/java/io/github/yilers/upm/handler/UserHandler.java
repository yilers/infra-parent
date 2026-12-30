package io.github.yilers.upm.handler;

import cn.dev33.satoken.stp.StpUtil;
import cn.hutool.v7.core.collection.CollUtil;
import cn.hutool.v7.core.util.ObjUtil;
import cn.hutool.v7.core.text.StrUtil;
import cn.hutool.v7.crypto.digest.BCrypt;
import cn.hutool.v7.extra.spring.cglib.CglibUtil;
import com.alicp.jetcache.anno.CacheInvalidate;
import com.baomidou.mybatisplus.core.plugins.IgnoreStrategy;
import com.baomidou.mybatisplus.core.plugins.InterceptorIgnoreHelper;
import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import io.github.yilers.api.permission.field.FieldOperation;
import io.github.yilers.core.constant.CommonConst;
import io.github.yilers.core.enums.UserTypeEnum;
import io.github.yilers.upm.entity.Permission;
import io.github.yilers.upm.entity.Role;
import io.github.yilers.upm.entity.User;
import io.github.yilers.upm.enums.UserDisableTypeEnum;
import io.github.yilers.upm.i18n.UpmMessage;
import io.github.yilers.upm.request.UserPageRequest;
import io.github.yilers.upm.request.UserProfileUpdateRequest;
import io.github.yilers.upm.request.UserRequest;
import io.github.yilers.upm.request.UserStatusRequest;
import io.github.yilers.upm.request.UserUpdatePwdRequest;
import io.github.yilers.upm.response.UserInfoResponse;
import io.github.yilers.upm.response.DeptLeaderResponse;
import io.github.yilers.upm.service.RolePermissionService;
import io.github.yilers.upm.service.DeptLeaderService;
import io.github.yilers.upm.service.UserRoleService;
import io.github.yilers.upm.service.UserService;
import io.github.yilers.api.base.BasePageRequest;
import io.github.yilers.upm.support.PasswordDigest;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.web.i18n.CommonMessage;
import io.github.yilers.web.permission.field.FieldPermissionService;
import jakarta.annotation.Resource;
import io.github.yilers.web.permission.row.RowPermissionService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;

@Slf4j
@Component
@RequiredArgsConstructor
public class UserHandler {
    private final UserService userService;
    private final UserRoleService userRoleService;
    private final RolePermissionService rolePermissionService;
    private final CommonHandler commonHandler;
    private final RowPermissionService rowPermissionService;
    private final AuthHandler authHandler;
    private final ApplicationAccessHandler applicationAccessHandler;
    private final LoginRiskHandler loginRiskHandler;
    private final DeptLeaderHandler deptLeaderHandler;
    private final DeptLeaderService deptLeaderService;
    private final RoleAssignmentHandler roleAssignmentHandler;
    @Resource
    private FieldPermissionService fieldPermissionService;

    public UserInfoResponse currentInfo() {
        long userId = StpUtil.getLoginIdAsLong();
        UserInfoResponse userInfo = CglibUtil.copy(userService.currentInfo(userId), UserInfoResponse.class);
        userInfo.setRoleList(userRoleService.findRoleListByUserId(userId));
        userInfo.setPermissionList(applicationAccessHandler.currentPermissions(userId));
        userInfo.setInitPwd(UserExpandHelper.isInitPwd(userInfo.getExpand()));
        userInfo.setDeptLeaderList(deptLeaderHandler.findCurrentByUserIds(List.of(userId))
                .getOrDefault(userId, List.of()));
        return userInfo;
    }

    /**
     * 只更新当前登录用户的个人字段，不接受客户端提供用户ID或管理字段。
     */
    @Transactional(rollbackFor = Exception.class)
    public void updateProfile(UserProfileUpdateRequest request) {
        long userId = StpUtil.getLoginIdAsLong();
        User updateUser = new User();
        updateUser.setId(userId);
        updateUser.setVersion(request.getVersion());
        updateUser.setName(request.getName());
        updateUser.setNickname(request.getNickname());
        updateUser.setGender(request.getGender());
        updateUser.setPhoto(request.getPhoto());
        updateUser.setEmail(request.getEmail());
        updateUser.setPhone(request.getPhone());
        if (!userService.updateById(updateUser)) {
            throw new CommonException(UpmMessage.USER_UPDATE_CONFLICT_REFRESH);
        }
        userService.cleanCache(userId);
    }

    /**
     * 查询用户数据权限
     * null为全部权限 仅自己返回 -1 其他返回部门ids
     * @param userId 用户id
     * @return null/-1/ids
     */
    public List<Long> findDataScopeByUserId(Long userId) {
        return commonHandler.findDataScopeByUserId(userId, null);
    }

    /**
     * 重载方法
     * 配置 context-path: /api
     * 访问 <a href="http://localhost:9000/api/user/list">...</a>
     * getContextPath()	/api
     * getServletPath()	/user/list
     * getRequestURI()	/api/user/list
     * getRequestURL()	<a href="http://localhost:9000/api/user/list">...</a>
     *
     * @param userId 用户id
     * @param requestPath 传入的请求接口 eg: /user/list
     * @return 权限
     */
    public List<Long> findDataScopeByUserId(Long userId, String requestPath) {
        return commonHandler.findDataScopeByUserId(userId, requestPath);
    }

    /**
     * 新增用户
     * @param request 用户信息
     */
    @Transactional(rollbackFor = Exception.class)
    public Long addUser(UserRequest request) {
        String account = request.getAccount();
        User user = userService.findByAccount(account);
        if (ObjUtil.isNotEmpty(user)) {
            throw new CommonException(UpmMessage.USER_ACCOUNT_EXISTS);
        }
        rowPermissionService.checkPermission(StpUtil.getLoginIdAsLong(), request.getDeptId());
        List<Long> roleIds = roleAssignmentHandler.rolesForUser(null, request.getRoleIdList());
        User addUser = CglibUtil.copy(request, User.class);
        addUser.setUserType(UserTypeEnum.ADMIN.getCode());
        addUser.setPassword(hashPassword(request.getPassword()));
        addUser.setExpand(UserExpandHelper.setInitPwd(addUser.getExpand(), true));
        addUser.setUsable(CommonConst.YES);
        addUser.setVersion(1);
        boolean save = userService.save(addUser);
        if (save) {
            userRoleService.saveUserRoleRelation(addUser.getId(), roleIds);
        }
        return addUser.getId();
    }

    @Transactional(rollbackFor = Exception.class)
    public void updateUser(UserRequest request) {
        Long id = request.getId();
        User oldUser = userService.getById(id);
        if (oldUser == null) {
            throw new CommonException(UpmMessage.USER_NOT_FOUND);
        }
        if (CommonConst.NO.equals(oldUser.getOperable())) {
            throw new CommonException(UpmMessage.USER_NOT_OPERABLE);
        }
        long currentUserId = StpUtil.getLoginIdAsLong();
        // 先校验原部门，防止通过修改部门操作数据范围外的用户。
        rowPermissionService.checkPermission(currentUserId, oldUser.getDeptId());
        if (!Objects.equals(oldUser.getDeptId(), request.getDeptId())) {
            rowPermissionService.checkPermission(currentUserId, request.getDeptId());
        }
        String account = request.getAccount();
        User user = userService.findByAccount(account);
        if (ObjUtil.isNotEmpty(user) && !user.getId().equals(id)) {
            throw new CommonException(UpmMessage.USER_ACCOUNT_EXISTS);
        }
        List<Long> roleIds = roleAssignmentHandler.rolesForUser(id, request.getRoleIdList());
        String originalPhone = oldUser.getPhone();
        String originalEmail = oldUser.getEmail();
        boolean phoneSubmitted = request.getPhone() != null || FieldPermissionService.wasSubmitted(request, "phone");
        boolean emailSubmitted = request.getEmail() != null || FieldPermissionService.wasSubmitted(request, "email");
        CglibUtil.copy(request, oldUser);
        // 原有表单仍可提交完整对象，但省略受保护字段必须保留数据库原值。
        if (!phoneSubmitted) oldUser.setPhone(originalPhone);
        if (!emailSubmitted) oldUser.setEmail(originalEmail);
        if (StrUtil.isNotBlank(request.getPassword())) {
            oldUser.setPassword(hashPassword(request.getPassword()));
            oldUser.setExpand(UserExpandHelper.setInitPwd(oldUser.getExpand(), true));
        } else {
            // 普通资料编辑省略密码时，跳过密码列更新。
            oldUser.setPassword(null);
        }
        // MP默认忽略null更新；显式清空联系方式时使用set，省略字段仍保留原值。
        boolean clearPhone = phoneSubmitted && request.getPhone() == null;
        boolean clearEmail = emailSubmitted && request.getEmail() == null;
        boolean b = clearPhone || clearEmail
                ? userService.update(oldUser, Wrappers.<User>lambdaUpdate()
                        .eq(User::getId, id).set(clearPhone, User::getPhone, null).set(clearEmail, User::getEmail, null))
                : userService.updateById(oldUser);
        if (!b) {
            throw new CommonException(CommonMessage.UPDATE_CONFLICT);
        }
        userRoleService.deleteByUserId(id);
        userRoleService.saveUserRoleRelation(id, roleIds);
        // 清理当前人缓存
        userService.cleanCache(id);
    }

    @Transactional(rollbackFor = Exception.class)
    @CacheInvalidate(name = CommonConst.USER_CACHE_NAME, key = "#dto.id")
    @CacheInvalidate(name = CommonConst.USER_CURRENT_INFO_CACHE_NAME, key = "#dto.id")
    public void usable(UserStatusRequest dto) {
        Long id = dto.getId();
        User user = userService.getById(id);
        if (user == null) {
            throw new CommonException(UpmMessage.USER_NOT_FOUND);
        }
        if (CommonConst.NO.equals(user.getOperable())) {
            throw new CommonException(UpmMessage.USER_NOT_OPERABLE);
        }
        rowPermissionService.checkPermission(StpUtil.getLoginIdAsLong(), user.getDeptId());
        if (id.equals(StpUtil.getLoginIdAsLong())) {
            throw new CommonException(UpmMessage.USER_CANNOT_OPERATE_SELF);
        }
        if (!Objects.equals(dto.getVersion(), user.getVersion())) {
            throw new CommonException(CommonMessage.UPDATE_CONFLICT);
        }
        boolean disable = CommonConst.NO.equals(dto.getUsable());
        UserDisableTypeEnum type = disable ? dto.getDisableType() : null;
        String reason = disable && StrUtil.isNotBlank(dto.getDisableReason()) ? dto.getDisableReason().strip() : null;
        if (disable && type == null) {
            throw new CommonException(UpmMessage.USER_DISABLE_TYPE_REQUIRED);
        }
        if (type == UserDisableTypeEnum.BANNED && reason == null) {
            throw new CommonException(UpmMessage.USER_BAN_REASON_REQUIRED);
        }
        boolean becomingDisabled = disable && CommonConst.YES.equals(user.getUsable());
        if (becomingDisabled && !deptLeaderService.findCurrentByUserIds(List.of(id)).isEmpty()) {
            throw new CommonException(UpmMessage.USER_DEPT_LEADER);
        }
        // 用局部实体触发乐观锁和更新时间填充，显式写入 null 清除旧原因，不影响管理备注。
        User patch = new User();
        patch.setVersion(dto.getVersion());
        patch.setUsable(dto.getUsable());
        if (!userService.update(patch, Wrappers.<User>lambdaUpdate()
                .eq(User::getId, id)
                .set(User::getDisableType, type == null ? null : type.getCode())
                .set(User::getDisableReason, reason))) {
            throw new CommonException(CommonMessage.UPDATE_CONFLICT);
        }
        if (becomingDisabled) {
            authHandler.logout(id);
        }
    }

    public Page<UserInfoResponse> page(BasePageRequest<UserPageRequest> request) {
        UserPageRequest query = request.getData();
        if (query == null) {
            query = new UserPageRequest();
            request.setData(query);
        }
        // 禁止通过隐藏字段筛选或排序推测原值，前端隐藏搜索项不能替代此校验。
        List<String> sorts = request.getSortFieldList() == null ? List.of() : request.getSortFieldList();
        if (StrUtil.isNotBlank(query.getPhone()) || sorts.contains("phone")) {
            fieldPermissionService.checkPermission("system:user:phone", "手机号", FieldOperation.QUERY);
        }
        if (StrUtil.isNotBlank(query.getEmail()) || sorts.contains("email")) {
            fieldPermissionService.checkPermission("system:user:email", "邮箱", FieldOperation.QUERY);
        }
        // 判断当前人有没有平台角色 没有则不能看到平台用户
        List<String> roleList = StpUtil.getRoleList(StpUtil.getLoginId());
        // 每次覆盖客户端值，隐藏文档字段并不等于禁止客户端提交。
        request.getData().setLookPlatformUser(CollUtil.contains(roleList, CommonConst.PLATFORM_ADMIN_ROLE_CODE)
                ? CommonConst.YES : CommonConst.NO);
        Page<?> p = new Page<>(request.getCurrent(), request.getSize());
        Page<UserInfoResponse> page = userService.findByPage(p, request);
        List<UserInfoResponse> records = page.getRecords();
        List<Long> userIdList = new ArrayList<>();
        for (UserInfoResponse record : records) {
            userIdList.add(record.getId());
        }
        if (CollUtil.isNotEmpty(userIdList)) {
            Map<Long, List<Role>> map = userRoleService.findRoleByUserIdList(userIdList);
            Map<Long, List<DeptLeaderResponse>> leaderMap =
                    deptLeaderHandler.findCurrentByUserIds(userIdList);
            for (UserInfoResponse record : records) {
                record.setRoleList(map.get(record.getId()));
                record.setDeptLeaderList(leaderMap.getOrDefault(record.getId(), List.of()));
            }
        }
        return page;
    }

    @Transactional(rollbackFor = Exception.class)
    public void deleteById(Long userId) {
        User user = userService.getById(userId);
        if (!deptLeaderService.findCurrentByUserIds(List.of(userId)).isEmpty()) {
            throw new CommonException(UpmMessage.USER_DEPT_LEADER);
        }
        if (CommonConst.NO.equals(user.getOperable())) {
            throw new CommonException(UpmMessage.USER_NOT_OPERABLE);
        }
        rowPermissionService.checkPermission(StpUtil.getLoginIdAsLong(), user.getDeptId());
        // 判断是不是自己 自己不能删除自己
        if (userId.equals(StpUtil.getLoginIdAsLong())) {
            throw new CommonException(UpmMessage.USER_CANNOT_DELETE_SELF);
        }
        userService.removeById(userId);
        userRoleService.deleteByUserId(userId);
        userService.cleanCache(userId);
    }

    /**
     * 解除用户账号密码登录的临时锁定，并清除当前统计周期内的失败次数。
     *
     * @param userId 用户ID
     */
    public void unlockLogin(Long userId) {
        User user = userService.getById(userId);
        if (user == null) {
            throw new CommonException(UpmMessage.USER_NOT_FOUND);
        }
        rowPermissionService.checkPermission(StpUtil.getLoginIdAsLong(), user.getDeptId());
        loginRiskHandler.clear(user);
    }

    @Transactional(rollbackFor = Exception.class)
    public void updatePwd(UserUpdatePwdRequest request) {
        Long userId = request.getUserId();
        User user = userService.getById(userId);
        if (CommonConst.NO.equals(user.getOperable())) {
            throw new CommonException(UpmMessage.USER_NOT_OPERABLE);
        }
        String oldPwd = request.getOldPwd();
        String newPwd = request.getNewPwd();
        if (!PasswordDigest.isValid(oldPwd) || !BCrypt.checkpw(oldPwd, user.getPassword())) {
            throw new CommonException(UpmMessage.USER_OLD_PASSWORD_INCORRECT);
        }
        String pwd = hashPassword(newPwd);
        User updateUser = new User();
        updateUser.setId(userId);
        updateUser.setPassword(pwd);
        updateUser.setVersion(user.getVersion());
        // 设置不为初始密码了
        updateUser.setExpand(UserExpandHelper.setInitPwd(user.getExpand(), false));
        boolean b = userService.updateById(updateUser);
        if (!b) {
            throw new CommonException(UpmMessage.USER_PASSWORD_UPDATE_FAILED);
        }
        userService.cleanCache(userId);
    }

    /** 拒绝旧摘要或误传的明文，避免写入新客户端无法校验的密码。 */
    private String hashPassword(String digest) {
        if (!PasswordDigest.isValid(digest)) {
            throw new CommonException(UpmMessage.USER_PASSWORD_DIGEST_INVALID);
        }
        return BCrypt.hashpw(digest);
    }
}
