-- 文件服务。停写执行，先核对同名表结构。默认仅给管理员分配菜单。

-- 存储平台
CREATE TABLE IF NOT EXISTS file_platform_config (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    name VARCHAR(80) NOT NULL COMMENT '存储平台显示名称',
    kind VARCHAR(16) NOT NULL COMMENT '存储类型，LOCAL 本地存储，S3 兼容 S3 协议的对象存储（含 RustFS）',
    endpoint VARCHAR(512) COMMENT '服务端访问对象存储的端点地址',
    sign_endpoint VARCHAR(512) COMMENT '浏览器预签名请求使用的端点地址，留空沿用 endpoint',
    bucket VARCHAR(100) COMMENT '对象存储桶名称',
    region VARCHAR(64) COMMENT '对象存储区域，用于 S3 请求签名',
    access_key VARCHAR(256) COMMENT '对象存储访问密钥标识（Access Key ID）',
    secret_cipher VARCHAR(1024) COMMENT '对象存储访问密钥密文（AES-256-GCM 加密后以 Base64 编码）',
    usable INT NOT NULL COMMENT '启用状态，1 启用，0 停用',
    version INT NOT NULL COMMENT '乐观锁版本号',
    create_id BIGINT COMMENT '创建用户ID',
    create_time DATETIME(3) NOT NULL COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL COMMENT '最后更新时间',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除标记，1 已删除，0 未删除'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='文件存储平台配置';

-- 租户上传规则
CREATE TABLE IF NOT EXISTS file_config (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    name VARCHAR(80) NOT NULL COMMENT '上传配置显示名称',
    code VARCHAR(64) NOT NULL COMMENT '上传配置编码，租户内未删除的记录唯一',
    platform_id BIGINT NOT NULL COMMENT '存储平台ID，关联 file_platform_config.id',
    prefix VARCHAR(160) NOT NULL COMMENT '存储目录前缀，允许为空字符串',
    extensions VARCHAR(512) NOT NULL COMMENT '允许的文件扩展名，不含点号，英文逗号分隔，* 表示不限制',
    mode VARCHAR(16) NOT NULL COMMENT '允许的上传通道，SERVER 后端上传，DIRECT 预签名直传，BOTH 两者均可',
    is_default INT NOT NULL COMMENT '是否为租户默认配置，1 是，0 否，上传时未指定编码则使用启用的默认配置',
    max_bytes BIGINT NOT NULL COMMENT '单个文件大小上限，单位为字节',
    instant INT NOT NULL COMMENT '是否允许同一调用者在本配置下秒传，1 允许，0 禁止',
    ttl_seconds INT NOT NULL COMMENT '预签名地址有效时长，单位为秒，范围 60 至 3600',
    usable INT NOT NULL COMMENT '启用状态，1 启用，0 停用',
    version INT NOT NULL COMMENT '乐观锁版本号',
    create_id BIGINT COMMENT '创建用户ID',
    create_time DATETIME(3) NOT NULL COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL COMMENT '最后更新时间',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除标记，1 已删除，0 未删除',
    active_code VARCHAR(64) GENERATED ALWAYS AS (CASE WHEN deleted=0 THEN code ELSE NULL END) STORED COMMENT '生成列，未删除时取配置编码，用于租户内编码唯一约束',
    UNIQUE (tenant_id,active_code),
    active_is_default INT GENERATED ALWAYS AS (CASE WHEN deleted=0 AND is_default=1 AND usable=1 THEN is_default ELSE NULL END) STORED COMMENT '生成列，仅启用且未删除的默认配置取 1，限制每个租户最多一条有效默认配置',
    UNIQUE (tenant_id,active_is_default),
    KEY idx_file_config_platform_id (tenant_id,platform_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='租户文件上传规则';

-- 外部调用凭证授权
CREATE TABLE IF NOT EXISTS file_config_grant (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    config_id BIGINT NOT NULL COMMENT '上传配置ID，关联 file_config.id',
    credential_id BIGINT NOT NULL COMMENT '获得此上传配置使用权的外部调用凭证ID',
    UNIQUE (tenant_id,config_id,credential_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='文件配置与外部调用凭证授权关系';

-- 物理文件
CREATE TABLE IF NOT EXISTS file_storage (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    platform_id BIGINT NOT NULL COMMENT '存储平台ID，关联 file_platform_config.id',
    object_key VARCHAR(512) NOT NULL COMMENT '物理文件在存储平台上的对象键或本地相对路径',
    file_size BIGINT NOT NULL COMMENT '文件实际大小，单位为字节',
    sha256 VARCHAR(64) COMMENT '文件内容的 SHA-256 摘要，64 位小写十六进制字符串',
    version INT NOT NULL COMMENT '乐观锁版本号',
    create_id BIGINT COMMENT '创建用户ID，外部凭证调用时为空',
    create_time DATETIME(3) NOT NULL COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL COMMENT '最后更新时间',
    KEY idx_file_storage_platform_id (tenant_id,platform_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='物理文件存储记录，可由多个逻辑文件共用';

-- 逻辑文件
CREATE TABLE IF NOT EXISTS file_info (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '逻辑文件ID，供业务系统保存和引用',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    storage_id BIGINT NOT NULL COMMENT '物理文件ID，关联 file_storage.id',
    config_id BIGINT NOT NULL COMMENT '上传配置ID，关联 file_config.id',
    file_name VARCHAR(255) NOT NULL COMMENT '文件显示名称，重命名不改变存储路径',
    file_size BIGINT NOT NULL COMMENT '文件实际大小，单位为字节',
    sha256 VARCHAR(64) COMMENT '文件内容的 SHA-256 摘要，64 位小写十六进制字符串',
    mode VARCHAR(24) NOT NULL COMMENT '实际上传方式，SERVER 后端普通上传，DIRECT 预签名直传，SERVER_MULTIPART 后端分片，DIRECT_MULTIPART 预签名分片，INSTANT 秒传',
    credential_id BIGINT COMMENT '外部调用凭证ID，用户登录上传时为空',
    request_id VARCHAR(64) COMMENT '外部调用方提供的文件请求编号，用于同一租户、同一凭证下的幂等校验',
    version INT NOT NULL COMMENT '乐观锁版本号',
    create_id BIGINT COMMENT '创建用户ID，外部凭证调用时为空',
    create_time DATETIME(3) NOT NULL COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL COMMENT '最后更新时间',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除标记，1 已删除，0 未删除',
    UNIQUE (tenant_id,credential_id,request_id),
    KEY idx_file_info_storage_id (tenant_id,storage_id),
    KEY idx_file_info_sha256 (tenant_id,config_id,sha256)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='逻辑文件记录，业务系统通过文件ID关联';

-- 跨请求上传任务
CREATE TABLE IF NOT EXISTS file_task (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    config_id BIGINT NOT NULL COMMENT '上传配置ID，关联 file_config.id',
    platform_id BIGINT NOT NULL COMMENT '存储平台ID，关联 file_platform_config.id',
    file_name VARCHAR(255) NOT NULL COMMENT '初始化上传时的原始文件名',
    object_key VARCHAR(512) NOT NULL COMMENT '本次上传的对象键，普通直传使用暂存键，分片上传使用最终对象键',
    file_size BIGINT NOT NULL COMMENT '调用方声明的文件总大小，单位为字节，完成时校验',
    sha256 VARCHAR(64) NOT NULL COMMENT '调用方声明的整文件 SHA-256 摘要，用于识别续传任务及完成校验',
    mode VARCHAR(24) NOT NULL COMMENT '任务上传方式，DIRECT 预签名直传，SERVER_MULTIPART 后端分片，DIRECT_MULTIPART 预签名分片',
    part_size BIGINT NOT NULL COMMENT '服务端确定的每片字节数，末片可更小，普通直传取文件总大小',
    upload_id VARCHAR(1024) COMMENT '存储平台返回的分片上传会话标识，普通直传时为空',
    status VARCHAR(16) NOT NULL COMMENT '任务状态，UPLOADING 上传中，COMPLETED 已完成，ABORTED 已取消',
    expire_time DATETIME(3) NOT NULL COMMENT '上传任务到期时间，到期后不可继续上传',
    file_id BIGINT COMMENT '上传完成后生成的逻辑文件ID，关联 file_info.id',
    credential_id BIGINT COMMENT '外部调用凭证ID，用户登录上传时为空',
    request_id VARCHAR(64) COMMENT '外部调用方提供的文件请求编号，用于同一租户、同一凭证下的幂等校验',
    version INT NOT NULL COMMENT '乐观锁版本号',
    create_id BIGINT COMMENT '创建用户ID，外部凭证调用时为空',
    create_time DATETIME(3) NOT NULL COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL COMMENT '最后更新时间',
    UNIQUE (tenant_id,credential_id,request_id),
    KEY idx_file_task_expire_time (status,expire_time),
    KEY idx_file_task_sha256 (tenant_id,config_id,sha256)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='预签名直传与分片上传任务';

-- 已确认的分片
CREATE TABLE IF NOT EXISTS file_part (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    task_id BIGINT NOT NULL COMMENT '上传任务ID，关联 file_task.id',
    part_number INT NOT NULL COMMENT '分片序号，从 1 开始，同一任务内唯一',
    part_size BIGINT NOT NULL COMMENT '该分片已上传的实际字节数',
    etag VARCHAR(256) NOT NULL COMMENT '存储平台返回的分片 ETag，用于分片识别和合并',
    UNIQUE (tenant_id,task_id,part_number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='已确认的上传分片，任务完成或取消后清理';

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),0,a.id,a.tenant_id,'文件管理',0,'file','lucide:folder','','',21,'web',1,1,0,1
FROM upm_application a
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.menu_url='file' AND x.permission_type=0);

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'存储平台',1,'platform','lucide:database','file/platform/index','file:platform:list',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.menu_url='file' AND p.permission_type=0
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:platform:list');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'维护平台',2,'','','','file:platform:edit',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/platform/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:platform:edit');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'删除平台',2,'','','','file:platform:delete',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/platform/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:platform:delete');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'文件配置',1,'config','lucide:settings','file/config/index','file:config:list',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.menu_url='file' AND p.permission_type=0
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:config:list');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'维护配置',2,'','','','file:config:edit',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/config/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:config:edit');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'删除配置',2,'','','','file:config:delete',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/config/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:config:delete');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'授权凭证',2,'','','','file:config:grant',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/config/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:config:grant');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'文件列表',1,'list','lucide:files','file/list/index','file:list:list',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.menu_url='file' AND p.permission_type=0
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:list');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'上传文件',2,'','','','file:list:upload',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:upload');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'下载文件',2,'','','','file:list:download',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:download');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'重命名',2,'','','','file:list:rename',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:rename');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'删除文件',2,'','','','file:list:delete',4,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:delete');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'管理租户文件',2,'','','','file:list:manage',5,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:manage');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'上传任务',1,'task','lucide:cloud-upload','file/task/index','file:task:list',4,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.menu_url='file' AND p.permission_type=0
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:task:list');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'取消任务',2,'','','','file:task:abort',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/task/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:task:abort');

SET @file_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'管理租户任务',2,'','','','file:task:manage',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/task/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:task:manage');
UPDATE upm_permission p JOIN upm_application a ON a.id=p.app_id
JOIN upm_application base_app ON base_app.tenant_id=1 AND base_app.code='infra' AND base_app.deleted=0
JOIN upm_permission base ON base.app_id=base_app.id AND base.tenant_id=1 AND base.device='web' AND base.deleted=0
AND ((p.permission_type=2 AND p.permission_code=base.permission_code) OR (p.permission_type<>2 AND p.menu_url=base.menu_url AND p.component=base.component AND base.permission_type=p.permission_type))
SET p.source_id=base.id WHERE a.code='infra' AND p.tenant_id<>1 AND p.source_id IS NULL AND p.deleted=0
AND ((p.menu_url='file' AND p.permission_type=0) OR p.component IN ('file/platform/index','file/config/index','file/list/index','file/task/index') OR p.permission_code LIKE 'file:%');

INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,'web' FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
JOIN upm_application a ON a.id=p.app_id AND a.code='infra' AND a.deleted=0
WHERE r.deleted=0 AND r.role_code IN ('platformAdmin','tenantAdmin') AND p.deleted=0 AND p.device='web'
AND (p.permission_code LIKE 'file:%' OR p.component IN ('file/platform/index','file/config/index','file/list/index','file/task/index') OR p.menu_url='file')
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id AND x.tenant_id=r.tenant_id);
