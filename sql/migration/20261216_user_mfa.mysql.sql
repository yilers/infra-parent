-- 停服备份后执行，按列检查，允许重复执行。
SET @mfa_ddl = IF(EXISTS(SELECT 1 FROM information_schema.columns
    WHERE table_schema = DATABASE() AND table_name = 'upm_tenant_login_policy' AND column_name = 'mfa_policy'),
    'SELECT 1', 'ALTER TABLE upm_tenant_login_policy ADD COLUMN mfa_policy VARCHAR(24) NOT NULL DEFAULT ''OPTIONAL'' COMMENT ''双因素认证策略 OPTIONAL / ADMIN_REQUIRED / ALL_REQUIRED''');
PREPARE mfa_stmt FROM @mfa_ddl;
EXECUTE mfa_stmt;
DEALLOCATE PREPARE mfa_stmt;
SET @mfa_ddl = IF(EXISTS(SELECT 1 FROM information_schema.columns
    WHERE table_schema = DATABASE() AND table_name = 'upm_tenant_login_policy' AND column_name = 'mfa_max_failures'),
    'SELECT 1', 'ALTER TABLE upm_tenant_login_policy ADD COLUMN mfa_max_failures INT NOT NULL DEFAULT 5 COMMENT ''二次验证连续失败上限''');
PREPARE mfa_stmt FROM @mfa_ddl;
EXECUTE mfa_stmt;
DEALLOCATE PREPARE mfa_stmt;
SET @mfa_ddl = IF(EXISTS(SELECT 1 FROM information_schema.columns
    WHERE table_schema = DATABASE() AND table_name = 'upm_tenant_login_policy' AND column_name = 'mfa_lock_minutes'),
    'SELECT 1', 'ALTER TABLE upm_tenant_login_policy ADD COLUMN mfa_lock_minutes INT NOT NULL DEFAULT 10 COMMENT ''二次验证锁定分钟数''');
PREPARE mfa_stmt FROM @mfa_ddl;
EXECUTE mfa_stmt;
DEALLOCATE PREPARE mfa_stmt;

-- 用户验证器绑定，解除绑定及管理员重置采用物理删除。
CREATE TABLE IF NOT EXISTS upm_user_mfa (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键',
    tenant_id BIGINT NOT NULL COMMENT '租户ID',
    user_id BIGINT NOT NULL COMMENT '用户ID',
    mfa_type VARCHAR(16) NOT NULL DEFAULT 'TOTP' COMMENT '认证器类型',
    secret_cipher VARCHAR(256) NOT NULL COMMENT '验证器种子密文',
    recovery_codes VARCHAR(640) NOT NULL COMMENT '剩余的一次性恢复码摘要',
    last_used_step BIGINT NOT NULL COMMENT '已使用的最大时间步',
    bind_time DATETIME(3) NOT NULL COMMENT '最后绑定时间',
    last_verify_time DATETIME(3) NOT NULL COMMENT '最后验证时间',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    CONSTRAINT uk_user_mfa_tenant_user UNIQUE (tenant_id, user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='用户验证器绑定';

-- 平台模板租户先登记按钮，其他已有租户通过“同步应用菜单”同步，再按需授权。
INSERT INTO upm_permission
    (id, parent_id, sort_number, permission_code, permission_name, permission_type,
     operable, usable, deleted, tenant_id, version, component, cache, link, device, create_id, app_id)
SELECT ids.next_id, p.parent_id, 9, 'system:user:mfa:reset', '重置双因素认证', 2,
       1, 1, 0, p.tenant_id, 1, '', 0, 0, 'web', 1, p.app_id
FROM upm_permission p
JOIN upm_application a ON a.id = p.app_id AND a.tenant_id = p.tenant_id AND a.code = 'infra' AND a.deleted = 0
CROSS JOIN (SELECT MAX(id) + 1 AS next_id FROM upm_permission) ids
LEFT JOIN upm_permission existing ON existing.tenant_id = p.tenant_id AND existing.app_id = p.app_id
    AND existing.device = p.device AND existing.permission_code = 'system:user:mfa:reset' AND existing.deleted = 0
WHERE p.tenant_id = 1 AND p.device = 'web' AND p.deleted = 0
    AND p.permission_code = 'system:user:unlock' AND existing.id IS NULL
LIMIT 1;

INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device)
SELECT r.id, p.id, r.tenant_id, p.device
FROM upm_role r
JOIN upm_permission p ON p.tenant_id = r.tenant_id AND p.permission_code = 'system:user:mfa:reset'
JOIN upm_application a ON a.id = p.app_id AND a.tenant_id = p.tenant_id AND a.code = 'infra' AND a.deleted = 0
LEFT JOIN upm_role_permission rp ON rp.role_id = r.id AND rp.permission_id = p.id AND rp.tenant_id = r.tenant_id
WHERE r.tenant_id = 1 AND r.role_code IN ('platformAdmin', 'tenantAdmin') AND r.deleted = 0
  AND p.device = 'web' AND p.deleted = 0 AND rp.role_id IS NULL;
