-- 组织同步，停写后执行。先检查同一租户和平台内是否存在重复的非空 union_id。
CREATE UNIQUE INDEX IF NOT EXISTS uk_user_third_union_platform ON upm_user_third(tenant_id,platform,union_id) WHERE union_id IS NOT NULL AND union_id <> '';
ALTER TABLE upm_third_auth_config ADD COLUMN IF NOT EXISTS external_org_id VARCHAR(100);
COMMENT ON COLUMN upm_third_auth_config.external_org_id IS '外部企业标识';
ALTER TABLE upm_third_auth_config ADD COLUMN IF NOT EXISTS sync_enabled SMALLINT NOT NULL DEFAULT 0;
COMMENT ON COLUMN upm_third_auth_config.sync_enabled IS '启用通讯录同步';
ALTER TABLE upm_third_auth_config ADD COLUMN IF NOT EXISTS sync_config TEXT;
COMMENT ON COLUMN upm_third_auth_config.sync_config IS '最近同步选项，不含密码';

CREATE TABLE IF NOT EXISTS upm_org_sync_mapping (
    id BIGINT NOT NULL,
    tenant_id BIGINT NOT NULL,
    platform VARCHAR(30) NOT NULL,
    external_org_id VARCHAR(100) NOT NULL,
    resource_type VARCHAR(10) NOT NULL,
    external_id VARCHAR(128) NOT NULL,
    local_id BIGINT NOT NULL,
    last_sync_time TIMESTAMP(3) NOT NULL,
    create_time TIMESTAMP(3) NOT NULL,
    update_time TIMESTAMP(3) NOT NULL,
    PRIMARY KEY (id),
    CONSTRAINT uk_org_external UNIQUE (tenant_id,platform,external_org_id,resource_type,external_id),
    CONSTRAINT uk_org_local UNIQUE (tenant_id,platform,external_org_id,resource_type,local_id)
);
COMMENT ON TABLE upm_org_sync_mapping IS '第三方组织映射';
COMMENT ON COLUMN upm_org_sync_mapping.id IS '主键';
COMMENT ON COLUMN upm_org_sync_mapping.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_org_sync_mapping.platform IS '第三方平台';
COMMENT ON COLUMN upm_org_sync_mapping.external_org_id IS '外部企业标识';
COMMENT ON COLUMN upm_org_sync_mapping.resource_type IS '资源类型DEPT或USER';
COMMENT ON COLUMN upm_org_sync_mapping.external_id IS '外部部门或用户ID';
COMMENT ON COLUMN upm_org_sync_mapping.local_id IS '本地部门或用户ID';
COMMENT ON COLUMN upm_org_sync_mapping.last_sync_time IS '最近同步时间';
COMMENT ON COLUMN upm_org_sync_mapping.create_time IS '创建时间';
COMMENT ON COLUMN upm_org_sync_mapping.update_time IS '修改时间';
CREATE INDEX IF NOT EXISTS idx_upm_org_sync_mapping ON upm_org_sync_mapping(tenant_id,resource_type,local_id);

CREATE TABLE IF NOT EXISTS upm_org_sync_log (
    id BIGINT NOT NULL,
    tenant_id BIGINT NOT NULL,
    platform VARCHAR(30) NOT NULL,
    external_org_id VARCHAR(100) NOT NULL,
    trigger_type VARCHAR(20) NOT NULL,
    sync_mode VARCHAR(20) NOT NULL,
    sync_config TEXT,
    status VARCHAR(20) NOT NULL,
    total_count INT NOT NULL,
    processed_count INT NOT NULL,
    dept_add_count INT NOT NULL,
    dept_update_count INT NOT NULL,
    user_add_count INT NOT NULL,
    user_update_count INT NOT NULL,
    skip_count INT NOT NULL,
    fail_count INT NOT NULL,
    error_message TEXT,
    start_time TIMESTAMP(3),
    end_time TIMESTAMP(3),
    create_id BIGINT NOT NULL,
    create_time TIMESTAMP(3) NOT NULL,
    update_time TIMESTAMP(3) NOT NULL,
    PRIMARY KEY (id)
);
COMMENT ON TABLE upm_org_sync_log IS '第三方组织同步批次';
COMMENT ON COLUMN upm_org_sync_log.id IS '同步批次ID';
COMMENT ON COLUMN upm_org_sync_log.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_org_sync_log.platform IS '第三方平台';
COMMENT ON COLUMN upm_org_sync_log.external_org_id IS '外部企业标识';
COMMENT ON COLUMN upm_org_sync_log.trigger_type IS '触发方式';
COMMENT ON COLUMN upm_org_sync_log.sync_mode IS '新增或新增并更新';
COMMENT ON COLUMN upm_org_sync_log.sync_config IS '本次同步选项快照，不含密码';
COMMENT ON COLUMN upm_org_sync_log.status IS '批次执行状态';
COMMENT ON COLUMN upm_org_sync_log.total_count IS '总记录数';
COMMENT ON COLUMN upm_org_sync_log.processed_count IS '已处理数';
COMMENT ON COLUMN upm_org_sync_log.dept_add_count IS '新增部门数';
COMMENT ON COLUMN upm_org_sync_log.dept_update_count IS '更新部门数';
COMMENT ON COLUMN upm_org_sync_log.user_add_count IS '新增员工数';
COMMENT ON COLUMN upm_org_sync_log.user_update_count IS '更新员工数';
COMMENT ON COLUMN upm_org_sync_log.skip_count IS '跳过数';
COMMENT ON COLUMN upm_org_sync_log.fail_count IS '失败数';
COMMENT ON COLUMN upm_org_sync_log.error_message IS '失败或冲突摘要';
COMMENT ON COLUMN upm_org_sync_log.start_time IS '开始时间';
COMMENT ON COLUMN upm_org_sync_log.end_time IS '结束时间';
COMMENT ON COLUMN upm_org_sync_log.create_id IS '操作人';
COMMENT ON COLUMN upm_org_sync_log.create_time IS '创建时间';
COMMENT ON COLUMN upm_org_sync_log.update_time IS '修改时间';
CREATE INDEX IF NOT EXISTS idx_upm_org_sync_log ON upm_org_sync_log(tenant_id,create_time);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY p.id),p.id,a.id,a.tenant_id,'同步组织',2,'system:thirdAuth:sync',5,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id
WHERE a.code='infra' AND a.deleted=0 AND p.deleted=0 AND p.device='web' AND p.component='system/third-auth/index'
AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='system:thirdAuth:sync');

INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,'web' FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
JOIN upm_application a ON a.id=p.app_id AND a.code='infra' AND a.deleted=0 AND a.tenant_id=p.tenant_id
WHERE r.deleted=0 AND r.role_code IN ('platformAdmin','tenantAdmin') AND p.deleted=0 AND p.device='web'
AND p.permission_code='system:thirdAuth:sync'
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id AND x.tenant_id=r.tenant_id);
