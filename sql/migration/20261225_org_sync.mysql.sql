-- 组织同步，停写后执行。先检查同一租户和平台内是否存在重复的非空 union_id。
UPDATE upm_user_third SET union_id=NULL WHERE union_id='';
SET @ddl=IF(EXISTS(SELECT 1 FROM information_schema.statistics WHERE table_schema=DATABASE() AND table_name='upm_user_third' AND index_name='uk_user_third_union_platform'), 'SELECT 1',
    'CREATE UNIQUE INDEX uk_user_third_union_platform ON upm_user_third(tenant_id,platform,union_id)');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @ddl=IF(EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='upm_third_auth_config' AND column_name='external_org_id'), 'SELECT 1',
    'ALTER TABLE upm_third_auth_config ADD COLUMN external_org_id VARCHAR(100) COMMENT ''外部企业标识''');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @ddl=IF(EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='upm_third_auth_config' AND column_name='sync_enabled'), 'SELECT 1',
    'ALTER TABLE upm_third_auth_config ADD COLUMN sync_enabled TINYINT NOT NULL DEFAULT 0 COMMENT ''启用通讯录同步''');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @ddl=IF(EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='upm_third_auth_config' AND column_name='sync_config'), 'SELECT 1',
    'ALTER TABLE upm_third_auth_config ADD COLUMN sync_config TEXT COMMENT ''最近同步选项，不含密码''');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

CREATE TABLE IF NOT EXISTS upm_org_sync_mapping (
    id BIGINT NOT NULL COMMENT '主键',
    tenant_id BIGINT NOT NULL COMMENT '租户ID',
    platform VARCHAR(30) NOT NULL COMMENT '第三方平台',
    external_org_id VARCHAR(100) NOT NULL COMMENT '外部企业标识',
    resource_type VARCHAR(10) NOT NULL COMMENT '资源类型DEPT或USER',
    external_id VARCHAR(128) NOT NULL COMMENT '外部部门或用户ID',
    local_id BIGINT NOT NULL COMMENT '本地部门或用户ID',
    last_sync_time DATETIME(3) NOT NULL COMMENT '最近同步时间',
    create_time DATETIME(3) NOT NULL COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL COMMENT '修改时间',
    PRIMARY KEY (id),
    CONSTRAINT uk_org_external UNIQUE (tenant_id,platform,external_org_id,resource_type,external_id),
    CONSTRAINT uk_org_local UNIQUE (tenant_id,platform,external_org_id,resource_type,local_id),
    INDEX idx_upm_org_sync_mapping (tenant_id,resource_type,local_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='第三方组织映射';

CREATE TABLE IF NOT EXISTS upm_org_sync_log (
    id BIGINT NOT NULL COMMENT '同步批次ID',
    tenant_id BIGINT NOT NULL COMMENT '租户ID',
    platform VARCHAR(30) NOT NULL COMMENT '第三方平台',
    external_org_id VARCHAR(100) NOT NULL COMMENT '外部企业标识',
    trigger_type VARCHAR(20) NOT NULL COMMENT '触发方式',
    sync_mode VARCHAR(20) NOT NULL COMMENT '新增或新增并更新',
    sync_config TEXT COMMENT '本次同步选项快照，不含密码',
    status VARCHAR(20) NOT NULL COMMENT '批次执行状态',
    total_count INT NOT NULL COMMENT '总记录数',
    processed_count INT NOT NULL COMMENT '已处理数',
    dept_add_count INT NOT NULL COMMENT '新增部门数',
    dept_update_count INT NOT NULL COMMENT '更新部门数',
    user_add_count INT NOT NULL COMMENT '新增员工数',
    user_update_count INT NOT NULL COMMENT '更新员工数',
    skip_count INT NOT NULL COMMENT '跳过数',
    fail_count INT NOT NULL COMMENT '失败数',
    error_message TEXT COMMENT '失败或冲突摘要',
    start_time DATETIME(3) COMMENT '开始时间',
    end_time DATETIME(3) COMMENT '结束时间',
    create_id BIGINT NOT NULL COMMENT '操作人',
    create_time DATETIME(3) NOT NULL COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL COMMENT '修改时间',
    PRIMARY KEY (id),
    INDEX idx_upm_org_sync_log (tenant_id,create_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='第三方组织同步批次';

SET @sync_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@sync_next:=@sync_next+1),p.id,a.id,a.tenant_id,'同步组织',2,'system:thirdAuth:sync',5,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id
WHERE a.code='infra' AND a.deleted=0 AND p.deleted=0 AND p.device='web' AND p.component='system/third-auth/index'
AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='system:thirdAuth:sync');

INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,'web' FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
JOIN upm_application a ON a.id=p.app_id AND a.code='infra' AND a.deleted=0 AND a.tenant_id=p.tenant_id
WHERE r.deleted=0 AND r.role_code IN ('platformAdmin','tenantAdmin') AND p.deleted=0 AND p.device='web'
AND p.permission_code='system:thirdAuth:sync'
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id AND x.tenant_id=r.tenant_id);
