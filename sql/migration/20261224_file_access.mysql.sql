-- 先执行 20261223 文件服务脚本。已有平台默认私有，不修改存储桶本身的策略。
SET @file_access_ddl = IF(
    EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
            AND table_name='file_platform_config' AND column_name='access_mode'),
    'SELECT 1',
    'ALTER TABLE file_platform_config ADD COLUMN access_mode VARCHAR(16) NOT NULL DEFAULT ''PRIVATE'' COMMENT ''文件访问方式，PRIVATE 临时授权链接，PUBLIC 公开读取（仅 S3）'' AFTER kind'
);
PREPARE file_access_stmt FROM @file_access_ddl;
EXECUTE file_access_stmt;
DEALLOCATE PREPARE file_access_stmt;

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'分享文件链接',2,'','','','file:list:share',6,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:share');

UPDATE upm_permission p JOIN upm_application a ON a.id=p.app_id
JOIN upm_application base_app ON base_app.tenant_id=1 AND base_app.code='infra' AND base_app.deleted=0
JOIN upm_permission base ON base.app_id=base_app.id AND base.tenant_id=1 AND base.device='web' AND base.deleted=0
AND ((p.permission_type=2 AND p.permission_code=base.permission_code) OR (p.permission_type<>2 AND p.menu_url=base.menu_url AND p.component=base.component AND base.permission_type=p.permission_type))
SET p.source_id=base.id WHERE a.code='infra' AND p.tenant_id<>1 AND p.source_id IS NULL AND p.deleted=0
AND p.permission_code='file:list:share';

INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,'web' FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
JOIN upm_application a ON a.id=p.app_id AND a.code='infra' AND a.deleted=0
WHERE r.deleted=0 AND r.role_code IN ('platformAdmin','tenantAdmin') AND p.deleted=0 AND p.device='web'
AND p.permission_code='file:list:share'
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id AND x.tenant_id=r.tenant_id);
