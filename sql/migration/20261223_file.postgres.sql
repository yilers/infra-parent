-- 文件服务。停写执行，先核对同名表结构。默认仅给管理员分配菜单。

-- 存储平台
CREATE TABLE IF NOT EXISTS file_platform_config (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    name VARCHAR(80) NOT NULL,
    kind VARCHAR(16) NOT NULL,
    endpoint VARCHAR(512),
    sign_endpoint VARCHAR(512),
    bucket VARCHAR(100),
    region VARCHAR(64),
    access_key VARCHAR(256),
    secret_cipher VARCHAR(1024),
    usable INT NOT NULL,
    version INT NOT NULL,
    create_id BIGINT,
    create_time TIMESTAMP(3) NOT NULL,
    update_time TIMESTAMP(3) NOT NULL,
    deleted INT NOT NULL DEFAULT 0
);
COMMENT ON TABLE file_platform_config IS '文件存储平台配置';
COMMENT ON COLUMN file_platform_config.id IS '主键ID';
COMMENT ON COLUMN file_platform_config.tenant_id IS '所属租户ID';
COMMENT ON COLUMN file_platform_config.name IS '存储平台显示名称';
COMMENT ON COLUMN file_platform_config.kind IS '存储类型，LOCAL 本地存储，S3 兼容 S3 协议的对象存储（含 RustFS）';
COMMENT ON COLUMN file_platform_config.endpoint IS '服务端访问对象存储的端点地址';
COMMENT ON COLUMN file_platform_config.sign_endpoint IS '浏览器预签名请求使用的端点地址，留空沿用 endpoint';
COMMENT ON COLUMN file_platform_config.bucket IS '对象存储桶名称';
COMMENT ON COLUMN file_platform_config.region IS '对象存储区域，用于 S3 请求签名';
COMMENT ON COLUMN file_platform_config.access_key IS '对象存储访问密钥标识（Access Key ID）';
COMMENT ON COLUMN file_platform_config.secret_cipher IS '对象存储访问密钥密文（AES-256-GCM 加密后以 Base64 编码）';
COMMENT ON COLUMN file_platform_config.usable IS '启用状态，1 启用，0 停用';
COMMENT ON COLUMN file_platform_config.version IS '乐观锁版本号';
COMMENT ON COLUMN file_platform_config.create_id IS '创建用户ID';
COMMENT ON COLUMN file_platform_config.create_time IS '创建时间';
COMMENT ON COLUMN file_platform_config.update_time IS '最后更新时间';
COMMENT ON COLUMN file_platform_config.deleted IS '逻辑删除标记，1 已删除，0 未删除';

-- 租户上传规则
CREATE TABLE IF NOT EXISTS file_config (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    name VARCHAR(80) NOT NULL,
    code VARCHAR(64) NOT NULL,
    platform_id BIGINT NOT NULL,
    prefix VARCHAR(160) NOT NULL,
    extensions VARCHAR(512) NOT NULL,
    mode VARCHAR(16) NOT NULL,
    is_default INT NOT NULL,
    max_bytes BIGINT NOT NULL,
    instant INT NOT NULL,
    ttl_seconds INT NOT NULL,
    usable INT NOT NULL,
    version INT NOT NULL,
    create_id BIGINT,
    create_time TIMESTAMP(3) NOT NULL,
    update_time TIMESTAMP(3) NOT NULL,
    deleted INT NOT NULL DEFAULT 0
);
COMMENT ON TABLE file_config IS '租户文件上传规则';
COMMENT ON COLUMN file_config.id IS '主键ID';
COMMENT ON COLUMN file_config.tenant_id IS '所属租户ID';
COMMENT ON COLUMN file_config.name IS '上传配置显示名称';
COMMENT ON COLUMN file_config.code IS '上传配置编码，租户内未删除的记录唯一';
COMMENT ON COLUMN file_config.platform_id IS '存储平台ID，关联 file_platform_config.id';
COMMENT ON COLUMN file_config.prefix IS '存储目录前缀，允许为空字符串';
COMMENT ON COLUMN file_config.extensions IS '允许的文件扩展名，不含点号，英文逗号分隔，* 表示不限制';
COMMENT ON COLUMN file_config.mode IS '允许的上传通道，SERVER 后端上传，DIRECT 预签名直传，BOTH 两者均可';
COMMENT ON COLUMN file_config.is_default IS '是否为租户默认配置，1 是，0 否，上传时未指定编码则使用启用的默认配置';
COMMENT ON COLUMN file_config.max_bytes IS '单个文件大小上限，单位为字节';
COMMENT ON COLUMN file_config.instant IS '是否允许同一调用者在本配置下秒传，1 允许，0 禁止';
COMMENT ON COLUMN file_config.ttl_seconds IS '预签名地址有效时长，单位为秒，范围 60 至 3600';
COMMENT ON COLUMN file_config.usable IS '启用状态，1 启用，0 停用';
COMMENT ON COLUMN file_config.version IS '乐观锁版本号';
COMMENT ON COLUMN file_config.create_id IS '创建用户ID';
COMMENT ON COLUMN file_config.create_time IS '创建时间';
COMMENT ON COLUMN file_config.update_time IS '最后更新时间';
COMMENT ON COLUMN file_config.deleted IS '逻辑删除标记，1 已删除，0 未删除';
CREATE UNIQUE INDEX IF NOT EXISTS uk_file_config_code ON file_config(tenant_id,code) WHERE deleted=0;
CREATE UNIQUE INDEX IF NOT EXISTS uk_file_config_is_default ON file_config(tenant_id,is_default) WHERE deleted=0 AND is_default=1 AND usable=1;
CREATE INDEX IF NOT EXISTS idx_file_config_platform_id ON file_config (tenant_id,platform_id);

-- 外部调用凭证授权
CREATE TABLE IF NOT EXISTS file_config_grant (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    config_id BIGINT NOT NULL,
    credential_id BIGINT NOT NULL,
    UNIQUE (tenant_id,config_id,credential_id)
);
COMMENT ON TABLE file_config_grant IS '文件配置与外部调用凭证授权关系';
COMMENT ON COLUMN file_config_grant.id IS '主键ID';
COMMENT ON COLUMN file_config_grant.tenant_id IS '所属租户ID';
COMMENT ON COLUMN file_config_grant.config_id IS '上传配置ID，关联 file_config.id';
COMMENT ON COLUMN file_config_grant.credential_id IS '获得此上传配置使用权的外部调用凭证ID';

-- 物理文件
CREATE TABLE IF NOT EXISTS file_storage (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    platform_id BIGINT NOT NULL,
    object_key VARCHAR(512) NOT NULL,
    file_size BIGINT NOT NULL,
    sha256 VARCHAR(64),
    version INT NOT NULL,
    create_id BIGINT,
    create_time TIMESTAMP(3) NOT NULL,
    update_time TIMESTAMP(3) NOT NULL
);
COMMENT ON TABLE file_storage IS '物理文件存储记录，可由多个逻辑文件共用';
COMMENT ON COLUMN file_storage.id IS '主键ID';
COMMENT ON COLUMN file_storage.tenant_id IS '所属租户ID';
COMMENT ON COLUMN file_storage.platform_id IS '存储平台ID，关联 file_platform_config.id';
COMMENT ON COLUMN file_storage.object_key IS '物理文件在存储平台上的对象键或本地相对路径';
COMMENT ON COLUMN file_storage.file_size IS '文件实际大小，单位为字节';
COMMENT ON COLUMN file_storage.sha256 IS '文件内容的 SHA-256 摘要，64 位小写十六进制字符串';
COMMENT ON COLUMN file_storage.version IS '乐观锁版本号';
COMMENT ON COLUMN file_storage.create_id IS '创建用户ID，外部凭证调用时为空';
COMMENT ON COLUMN file_storage.create_time IS '创建时间';
COMMENT ON COLUMN file_storage.update_time IS '最后更新时间';
CREATE INDEX IF NOT EXISTS idx_file_storage_platform_id ON file_storage (tenant_id,platform_id);

-- 逻辑文件
CREATE TABLE IF NOT EXISTS file_info (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    storage_id BIGINT NOT NULL,
    config_id BIGINT NOT NULL,
    file_name VARCHAR(255) NOT NULL,
    file_size BIGINT NOT NULL,
    sha256 VARCHAR(64),
    mode VARCHAR(24) NOT NULL,
    credential_id BIGINT,
    request_id VARCHAR(64),
    version INT NOT NULL,
    create_id BIGINT,
    create_time TIMESTAMP(3) NOT NULL,
    update_time TIMESTAMP(3) NOT NULL,
    deleted INT NOT NULL DEFAULT 0,
    UNIQUE (tenant_id,credential_id,request_id)
);
COMMENT ON TABLE file_info IS '逻辑文件记录，业务系统通过文件ID关联';
COMMENT ON COLUMN file_info.id IS '逻辑文件ID，供业务系统保存和引用';
COMMENT ON COLUMN file_info.tenant_id IS '所属租户ID';
COMMENT ON COLUMN file_info.storage_id IS '物理文件ID，关联 file_storage.id';
COMMENT ON COLUMN file_info.config_id IS '上传配置ID，关联 file_config.id';
COMMENT ON COLUMN file_info.file_name IS '文件显示名称，重命名不改变存储路径';
COMMENT ON COLUMN file_info.file_size IS '文件实际大小，单位为字节';
COMMENT ON COLUMN file_info.sha256 IS '文件内容的 SHA-256 摘要，64 位小写十六进制字符串';
COMMENT ON COLUMN file_info.mode IS '实际上传方式，SERVER 后端普通上传，DIRECT 预签名直传，SERVER_MULTIPART 后端分片，DIRECT_MULTIPART 预签名分片，INSTANT 秒传';
COMMENT ON COLUMN file_info.credential_id IS '外部调用凭证ID，用户登录上传时为空';
COMMENT ON COLUMN file_info.request_id IS '外部调用方提供的文件请求编号，用于同一租户、同一凭证下的幂等校验';
COMMENT ON COLUMN file_info.version IS '乐观锁版本号';
COMMENT ON COLUMN file_info.create_id IS '创建用户ID，外部凭证调用时为空';
COMMENT ON COLUMN file_info.create_time IS '创建时间';
COMMENT ON COLUMN file_info.update_time IS '最后更新时间';
COMMENT ON COLUMN file_info.deleted IS '逻辑删除标记，1 已删除，0 未删除';
CREATE INDEX IF NOT EXISTS idx_file_info_storage_id ON file_info (tenant_id,storage_id);
CREATE INDEX IF NOT EXISTS idx_file_info_sha256 ON file_info (tenant_id,config_id,sha256);

-- 跨请求上传任务
CREATE TABLE IF NOT EXISTS file_task (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    config_id BIGINT NOT NULL,
    platform_id BIGINT NOT NULL,
    file_name VARCHAR(255) NOT NULL,
    object_key VARCHAR(512) NOT NULL,
    file_size BIGINT NOT NULL,
    sha256 VARCHAR(64) NOT NULL,
    mode VARCHAR(24) NOT NULL,
    part_size BIGINT NOT NULL,
    upload_id VARCHAR(1024),
    status VARCHAR(16) NOT NULL,
    expire_time TIMESTAMP(3) NOT NULL,
    file_id BIGINT,
    credential_id BIGINT,
    request_id VARCHAR(64),
    version INT NOT NULL,
    create_id BIGINT,
    create_time TIMESTAMP(3) NOT NULL,
    update_time TIMESTAMP(3) NOT NULL,
    UNIQUE (tenant_id,credential_id,request_id)
);
COMMENT ON TABLE file_task IS '预签名直传与分片上传任务';
COMMENT ON COLUMN file_task.id IS '主键ID';
COMMENT ON COLUMN file_task.tenant_id IS '所属租户ID';
COMMENT ON COLUMN file_task.config_id IS '上传配置ID，关联 file_config.id';
COMMENT ON COLUMN file_task.platform_id IS '存储平台ID，关联 file_platform_config.id';
COMMENT ON COLUMN file_task.file_name IS '初始化上传时的原始文件名';
COMMENT ON COLUMN file_task.object_key IS '本次上传的对象键，普通直传使用暂存键，分片上传使用最终对象键';
COMMENT ON COLUMN file_task.file_size IS '调用方声明的文件总大小，单位为字节，完成时校验';
COMMENT ON COLUMN file_task.sha256 IS '调用方声明的整文件 SHA-256 摘要，用于识别续传任务及完成校验';
COMMENT ON COLUMN file_task.mode IS '任务上传方式，DIRECT 预签名直传，SERVER_MULTIPART 后端分片，DIRECT_MULTIPART 预签名分片';
COMMENT ON COLUMN file_task.part_size IS '服务端确定的每片字节数，末片可更小，普通直传取文件总大小';
COMMENT ON COLUMN file_task.upload_id IS '存储平台返回的分片上传会话标识，普通直传时为空';
COMMENT ON COLUMN file_task.status IS '任务状态，UPLOADING 上传中，COMPLETED 已完成，ABORTED 已取消';
COMMENT ON COLUMN file_task.expire_time IS '上传任务到期时间，到期后不可继续上传';
COMMENT ON COLUMN file_task.file_id IS '上传完成后生成的逻辑文件ID，关联 file_info.id';
COMMENT ON COLUMN file_task.credential_id IS '外部调用凭证ID，用户登录上传时为空';
COMMENT ON COLUMN file_task.request_id IS '外部调用方提供的文件请求编号，用于同一租户、同一凭证下的幂等校验';
COMMENT ON COLUMN file_task.version IS '乐观锁版本号';
COMMENT ON COLUMN file_task.create_id IS '创建用户ID，外部凭证调用时为空';
COMMENT ON COLUMN file_task.create_time IS '创建时间';
COMMENT ON COLUMN file_task.update_time IS '最后更新时间';
CREATE INDEX IF NOT EXISTS idx_file_task_expire_time ON file_task (status,expire_time);
CREATE INDEX IF NOT EXISTS idx_file_task_sha256 ON file_task (tenant_id,config_id,sha256);

-- 已确认的分片
CREATE TABLE IF NOT EXISTS file_part (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    task_id BIGINT NOT NULL,
    part_number INT NOT NULL,
    part_size BIGINT NOT NULL,
    etag VARCHAR(256) NOT NULL,
    UNIQUE (tenant_id,task_id,part_number)
);
COMMENT ON TABLE file_part IS '已确认的上传分片，任务完成或取消后清理';
COMMENT ON COLUMN file_part.id IS '主键ID';
COMMENT ON COLUMN file_part.tenant_id IS '所属租户ID';
COMMENT ON COLUMN file_part.task_id IS '上传任务ID，关联 file_task.id';
COMMENT ON COLUMN file_part.part_number IS '分片序号，从 1 开始，同一任务内唯一';
COMMENT ON COLUMN file_part.part_size IS '该分片已上传的实际字节数';
COMMENT ON COLUMN file_part.etag IS '存储平台返回的分片 ETag，用于分片识别和合并';

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),0,a.id,a.tenant_id,'文件管理',0,'file','lucide:folder','','',21,'web',1,1,0,1
FROM upm_application a
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.menu_url='file' AND x.permission_type=0);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'存储平台',1,'platform','lucide:database','file/platform/index','file:platform:list',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.menu_url='file' AND p.permission_type=0
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:platform:list');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'维护平台',2,'','','','file:platform:edit',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/platform/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:platform:edit');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'删除平台',2,'','','','file:platform:delete',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/platform/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:platform:delete');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'文件配置',1,'config','lucide:settings','file/config/index','file:config:list',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.menu_url='file' AND p.permission_type=0
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:config:list');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'维护配置',2,'','','','file:config:edit',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/config/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:config:edit');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'删除配置',2,'','','','file:config:delete',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/config/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:config:delete');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'授权凭证',2,'','','','file:config:grant',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/config/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:config:grant');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'文件列表',1,'list','lucide:files','file/list/index','file:list:list',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.menu_url='file' AND p.permission_type=0
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:list');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'上传文件',2,'','','','file:list:upload',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:upload');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'下载文件',2,'','','','file:list:download',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:download');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'重命名',2,'','','','file:list:rename',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:rename');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'删除文件',2,'','','','file:list:delete',4,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:delete');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'管理租户文件',2,'','','','file:list:manage',5,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:manage');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'上传任务',1,'task','lucide:cloud-upload','file/task/index','file:task:list',4,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.menu_url='file' AND p.permission_type=0
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:task:list');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'取消任务',2,'','','','file:task:abort',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/task/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:task:abort');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'管理租户任务',2,'','','','file:task:manage',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/task/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:task:manage');
UPDATE upm_permission p SET source_id=base.id FROM upm_application a,upm_application base_app,upm_permission base
WHERE p.app_id=a.id AND a.code='infra' AND p.tenant_id<>1 AND p.source_id IS NULL AND p.deleted=0
AND base_app.tenant_id=1 AND base_app.code='infra' AND base_app.deleted=0 AND base.app_id=base_app.id
AND base.tenant_id=1 AND base.device='web' AND base.deleted=0
AND ((p.permission_type=2 AND p.permission_code=base.permission_code) OR (p.permission_type<>2 AND p.menu_url=base.menu_url AND p.component=base.component AND base.permission_type=p.permission_type))
AND ((p.menu_url='file' AND p.permission_type=0) OR p.component IN ('file/platform/index','file/config/index','file/list/index','file/task/index') OR p.permission_code LIKE 'file:%');

INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,'web' FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
JOIN upm_application a ON a.id=p.app_id AND a.code='infra' AND a.deleted=0
WHERE r.deleted=0 AND r.role_code IN ('platformAdmin','tenantAdmin') AND p.deleted=0 AND p.device='web'
AND (p.permission_code LIKE 'file:%' OR p.component IN ('file/platform/index','file/config/index','file/list/index','file/task/index') OR p.menu_url='file')
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id AND x.tenant_id=r.tenant_id);
