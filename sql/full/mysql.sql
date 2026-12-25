-- MySQL 5.7 / 8.x 全量初始化：仅在空数据库执行一次。
-- 已包含截至2026-09-07的应用改造，不要再执行同版本增量迁移。
-- 执行前阅读 sql/README.md；已有数据库请使用 sql/migration/。
-- 系统调用凭证与短链基础表。MySQL 5.7+/PostgreSQL。
-- 仅建表，不创建凭证、不复制密钥、不修改已有数据。执行前备份。
-- IF NOT EXISTS 仅支持完整建表后的重跑，不会修复已有表的字段差异。

CREATE TABLE IF NOT EXISTS upm_api_credential (
    id BIGINT NOT NULL COMMENT '主键ID',
    name VARCHAR(100) NOT NULL COMMENT '凭证名称',
    access_key VARCHAR(64) NOT NULL COMMENT '全局唯一的公开调用标识',
    secret_cipher VARCHAR(512) NOT NULL COMMENT '加密保存的调用密钥，禁止向列表和日志输出',
    expire_time DATETIME(3) NULL COMMENT '失效时间，空表示长期有效',
    rate_limit INT NOT NULL DEFAULT 600 COMMENT '每分钟允许调用次数',
    tenant_id BIGINT NOT NULL COMMENT '所属租户，必须来自可信上下文',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    usable INT NOT NULL DEFAULT 1 COMMENT '是否启用，1启用0停用',
    operable INT NOT NULL DEFAULT 1 COMMENT '是否允许操作',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除，删除不释放唯一标识',
    create_id BIGINT NULL COMMENT '用户创建人，系统调用为空',
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '修改时间，由应用更新',
    PRIMARY KEY (id),
    UNIQUE (access_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='系统调用凭证';

CREATE TABLE IF NOT EXISTS upm_api_credential_permission (
    id BIGINT NOT NULL COMMENT '主键ID',
    credential_id BIGINT NOT NULL COMMENT '调用凭证ID',
    permission_code VARCHAR(128) NOT NULL COMMENT '接口能力编码，不依赖接口路径',
    tenant_id BIGINT NOT NULL COMMENT '所属租户，必须来自可信上下文',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    usable INT NOT NULL DEFAULT 1 COMMENT '是否启用，1启用0停用',
    operable INT NOT NULL DEFAULT 1 COMMENT '是否允许操作',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除，删除不释放唯一标识',
    create_id BIGINT NULL COMMENT '用户创建人，系统调用为空',
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '修改时间，由应用更新',
    PRIMARY KEY (id),
    UNIQUE (tenant_id, credential_id, permission_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='系统调用接口授权';

CREATE TABLE IF NOT EXISTS shortlink_config (
    id BIGINT NOT NULL COMMENT '主键ID',
    name VARCHAR(100) NOT NULL COMMENT '配置名称',
    code VARCHAR(64) NOT NULL COMMENT '租户内唯一配置编码',
    target_type VARCHAR(16) NOT NULL COMMENT 'URL完整链接或TEMPLATE业务编码模板',
    url_template VARCHAR(2048) NULL COMMENT '模板必须包含{code}，只允许HTTP或HTTPS',
    default_valid_seconds BIGINT NULL COMMENT '默认有效秒数，空表示永久',
    tenant_id BIGINT NOT NULL COMMENT '所属租户，必须来自可信上下文',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    usable INT NOT NULL DEFAULT 1 COMMENT '是否启用，1启用0停用',
    operable INT NOT NULL DEFAULT 1 COMMENT '是否允许操作',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除，删除不释放唯一标识',
    create_id BIGINT NULL COMMENT '用户创建人，系统调用为空',
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '修改时间，由应用更新',
    PRIMARY KEY (id),
    UNIQUE (tenant_id, code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='短链配置';

CREATE TABLE IF NOT EXISTS shortlink_domain (
    id BIGINT NOT NULL COMMENT '主键ID',
    host VARCHAR(253) NOT NULL COMMENT '全局唯一的小写域名，不含端口和路径',
    scheme VARCHAR(8) NOT NULL DEFAULT 'https' COMMENT '公开链接协议，生产使用https',
    public_port INT NULL COMMENT '对外端口，空表示协议默认端口',
    tenant_id BIGINT NOT NULL COMMENT '所属租户，必须来自可信上下文',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    usable INT NOT NULL DEFAULT 1 COMMENT '是否启用，1启用0停用',
    operable INT NOT NULL DEFAULT 1 COMMENT '是否允许操作',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除，删除不释放唯一标识',
    create_id BIGINT NULL COMMENT '用户创建人，系统调用为空',
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '修改时间，由应用更新',
    PRIMARY KEY (id),
    UNIQUE (host)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='短链域名';

CREATE TABLE IF NOT EXISTS shortlink_namespace (
    id BIGINT NOT NULL COMMENT '主键ID',
    config_id BIGINT NOT NULL COMMENT '所属短链配置ID',
    domain_id BIGINT NOT NULL COMMENT '所属短链域名ID',
    path_code VARCHAR(32) NOT NULL COMMENT '域名下的路径段，如a，不含斜杠',
    generate_type VARCHAR(16) NOT NULL COMMENT 'AUTO号段生成或CUSTOM调用方指定',
    code_length INT NOT NULL COMMENT '短码长度，只支持6或8',
    code_algorithm VARCHAR(16) NOT NULL DEFAULT 'SEQUENTIAL' COMMENT '短码算法：SEQUENTIAL旧版顺序，FF1_V1打散，NONE自定义',
    code_key_cipher VARCHAR(128) NULL COMMENT 'namespace打散密钥密文，创建后不可更改',
    tenant_id BIGINT NOT NULL COMMENT '所属租户，必须来自可信上下文',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    usable INT NOT NULL DEFAULT 1 COMMENT '是否启用，1启用0停用',
    operable INT NOT NULL DEFAULT 1 COMMENT '是否允许操作',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除，删除不释放唯一标识',
    create_id BIGINT NULL COMMENT '用户创建人，系统调用为空',
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '修改时间，由应用更新',
    PRIMARY KEY (id),
    UNIQUE (domain_id, path_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='短链路径配置';

CREATE TABLE IF NOT EXISTS shortlink_config_grant (
    id BIGINT NOT NULL COMMENT '主键ID',
    config_id BIGINT NOT NULL COMMENT '短链配置ID',
    credential_id BIGINT NOT NULL COMMENT '同租户系统调用凭证ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户，必须来自可信上下文',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    usable INT NOT NULL DEFAULT 1 COMMENT '是否启用，1启用0停用',
    operable INT NOT NULL DEFAULT 1 COMMENT '是否允许操作',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除，删除不释放唯一标识',
    create_id BIGINT NULL COMMENT '用户创建人，系统调用为空',
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '修改时间，由应用更新',
    PRIMARY KEY (id),
    UNIQUE (tenant_id, config_id, credential_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='短链配置调用授权';

CREATE TABLE IF NOT EXISTS shortlink_link (
    id BIGINT NOT NULL COMMENT '主键ID',
    config_id BIGINT NOT NULL COMMENT '短链配置ID',
    namespace_id BIGINT NOT NULL COMMENT '路径配置ID',
    short_code VARCHAR(8) NOT NULL COMMENT '区分大小写的Base62短码',
    target_url VARCHAR(4096) NOT NULL COMMENT '生成时解析的目标地址快照',
    business_code VARCHAR(512) NULL COMMENT '调用方业务编码，不是配置编码',
    batch_id VARCHAR(128) NULL COMMENT '批次标识，单条创建为空',
    business_id VARCHAR(128) NULL COMMENT '批次内业务标识',
    request_id VARCHAR(128) NOT NULL COMMENT '配置内唯一的创建幂等标识',
    request_hash VARCHAR(64) NOT NULL COMMENT '请求参数SHA256摘要，用于检查幂等冲突',
    expire_time DATETIME(3) NULL COMMENT '短链失效时间，空表示永久',
    credential_id BIGINT NULL COMMENT '系统调用创建时的凭证ID，与用户创建人分开',
    tenant_id BIGINT NOT NULL COMMENT '所属租户，必须来自可信上下文',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    usable INT NOT NULL DEFAULT 1 COMMENT '是否启用，1启用0停用',
    operable INT NOT NULL DEFAULT 1 COMMENT '是否允许操作',
    deleted INT NOT NULL DEFAULT 0 COMMENT '逻辑删除，删除不释放唯一标识',
    create_id BIGINT NULL COMMENT '用户创建人，系统调用为空',
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '修改时间，由应用更新',
    PRIMARY KEY (id),
    UNIQUE (namespace_id, short_code),
    UNIQUE (tenant_id, config_id, request_id),
    INDEX idx_shortlink_link_batch (tenant_id, config_id, batch_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='短链记录';

CREATE TABLE IF NOT EXISTS shortlink_batch (
    id BIGINT NOT NULL PRIMARY KEY,
    config_id BIGINT NOT NULL,
    batch_id VARCHAR(128) NOT NULL,
    request_hash VARCHAR(64) NOT NULL,
    item_count INT NOT NULL,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    usable INT NOT NULL DEFAULT 1,
    operable INT NOT NULL DEFAULT 1,
    deleted INT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    UNIQUE KEY uk_shortlink_batch (tenant_id, config_id, batch_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='短链批次幂等记录';

-- 号段不得删除或回退；namespace删除后仍保留高水位。
CREATE TABLE IF NOT EXISTS shortlink_sequence (
    namespace_id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    max_allocated_id BIGINT NOT NULL DEFAULT 0,
    step INT NOT NULL DEFAULT 1000,
    update_time DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='短链号段高水位';
-- 部门表
CREATE TABLE upm_dept (
    id BIGINT NOT NULL COMMENT '主键ID',
    parent_id BIGINT COMMENT '父id',
    dept_code VARCHAR(30) NOT NULL COMMENT '部门编码',
    dept_name VARCHAR(30) NOT NULL COMMENT '部门名称',
    dept_desc VARCHAR(50) DEFAULT '' COMMENT '部门描述',
    sort_number INT COMMENT '排序',
    dept_deep INT COMMENT '深度',
    operable TINYINT DEFAULT 1 COMMENT '是否可操作 1-是 0-否',
    usable TINYINT DEFAULT 1 COMMENT '是否可用 1-启用 0-禁用',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    version int DEFAULT 1 COMMENT '版本号',
    create_id BIGINT DEFAULT 1 COMMENT '创建人id',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '修改时间',
    PRIMARY KEY (id),
    INDEX idx_parent_id (parent_id),
    INDEX idx_dept_code (dept_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='部门表';


INSERT INTO `upm_dept` (`id`, `parent_id`, `dept_code`, `dept_name`, `dept_desc`, `sort_number`, `dept_deep`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`) VALUES (10, 0, 'yilers', 'yilers', NULL, 1, 1, 1, 1, 0, 1, 1, '2026-01-08 15:42:17.808', '2026-01-08 15:42:17.808');



-- 职位表
CREATE TABLE upm_position (
    id BIGINT NOT NULL COMMENT '主键ID',
    position_code VARCHAR(30) NOT NULL COMMENT '职位编码',
    position_name VARCHAR(30) NOT NULL COMMENT '职位名称',
    position_desc VARCHAR(50) COMMENT '职位描述',
    sort_number INT COMMENT '排序',
    operable TINYINT DEFAULT 1 COMMENT '是否可操作 1-是 0-否',
    usable TINYINT DEFAULT 1 COMMENT '是否可用 1-启用 0-禁用',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    version int DEFAULT 1 COMMENT '版本号',
    create_id BIGINT DEFAULT 1 COMMENT '创建人id',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '修改时间',
    PRIMARY KEY (id),
    INDEX idx_position_code (position_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='职位表';

INSERT INTO `upm_position` (`id`, `position_code`, `position_name`, `position_desc`, `sort_number`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`) VALUES (10, 'dev', '开发', NULL, 1, 1, 1, 0, 1, 1, '2025-06-05 10:50:30.000', '2025-06-05 10:50:32.000');
INSERT INTO `upm_position` (`id`, `position_code`, `position_name`, `position_desc`, `sort_number`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`) VALUES (20, 'user', '员工', NULL, 2, 1, 1, 0, 1, 1, '2025-06-05 11:07:01.740', '2025-06-05 11:07:01.740');

-- 用户表
CREATE TABLE upm_user (
    id BIGINT NOT NULL COMMENT '主键ID',
    user_type VARCHAR(20) DEFAULT 'admin' COMMENT 'admin / user',
    account VARCHAR(50) DEFAULT '' COMMENT '账号',
    nickname VARCHAR(50) DEFAULT '' COMMENT '昵称',
    password VARCHAR(100) DEFAULT '' COMMENT '密码',
    dept_id BIGINT COMMENT '所属部门',
    position_id BIGINT COMMENT '所属职位',
    name VARCHAR(50) DEFAULT '' COMMENT '姓名',
    gender TINYINT COMMENT '性别 1-男 2-女',
    photo VARCHAR(255) DEFAULT '' COMMENT '头像',
    id_card VARCHAR(20) DEFAULT '' COMMENT '身份证编码',
    email VARCHAR(30) DEFAULT '' COMMENT '邮箱',
    phone VARCHAR(20)  DEFAULT '' COMMENT '手机',
    operable TINYINT DEFAULT 1 COMMENT '是否可操作 1-是 0-否',
    usable TINYINT DEFAULT 1 COMMENT '是否可用 1-启用 0-禁用',
    disable_type TINYINT COMMENT '不可用原因分类 1-停用 2-离职 3-封禁',
    disable_reason VARCHAR(500) COMMENT '停用、离职或封禁原因',
    remark VARCHAR(500) COMMENT '用户管理备注',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    version int DEFAULT 1 COMMENT '版本号',
    create_id BIGINT DEFAULT 1 COMMENT '创建人id',
    expand VARCHAR(200) DEFAULT '' COMMENT '扩展字段',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '修改时间',
    PRIMARY KEY (id),
    INDEX idx_dept_id (dept_id),
    INDEX idx_account (account)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='用户表';

INSERT INTO `upm_user` (`id`, `user_type`, `account`, `nickname`, `password`, `dept_id`, `position_id`, `name`, `gender`, `photo`, `id_card`, `email`, `phone`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_id`, `expand`, `create_time`, `update_time`) VALUES (10, 'admin', 'platform@yilers.com', '超级管理员', '$2a$10$1FylLzVNqSTschwjVyADUOcDplWdLJk2cF1N/5pd8yrep9O2RTVQa', 10, 10, '超级管理员', 1, NULL, NULL, NULL, NULL, 1, 1, 0, 1, 1, 1, '{\"initPwd\":true}', '2025-06-05 10:42:24.565', '2026-01-23 15:52:13.989');
INSERT INTO `upm_user` (`id`, `user_type`, `account`, `nickname`, `password`, `dept_id`, `position_id`, `name`, `gender`, `photo`, `id_card`, `email`, `phone`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_id`, `expand`, `create_time`, `update_time`) VALUES (20, 'admin', 'admin@yilers.com', '租户管理员', '$2a$10$1FylLzVNqSTschwjVyADUOcDplWdLJk2cF1N/5pd8yrep9O2RTVQa', 10, 10, '租户管理员', 1, '', '', '', '', 1, 1, 0, 1, 23, 10, '{\"initPwd\":true}', '2025-06-23 17:59:34.427', '2026-01-23 15:54:59.776');

-- 角色表
CREATE TABLE upm_role (
    id BIGINT NOT NULL COMMENT '主键ID',
    role_code VARCHAR(50) NOT NULL COMMENT '角色编码',
    role_name VARCHAR(100) NOT NULL COMMENT '角色名称',
    role_desc VARCHAR(255) COMMENT '角色描述',
    data_scope TINYINT NOT NULL DEFAULT 1 COMMENT '数据权限类型 1-全部 2-本部门及以下 3-本部门 4-自定义部门',
    operable TINYINT DEFAULT 1 COMMENT '是否可操作 1-是 0-否',
    usable TINYINT DEFAULT 1 COMMENT '是否可用 1-启用 0-禁用',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    expand VARCHAR(500) DEFAULT '' COMMENT '扩展字段',
    version int DEFAULT 1 COMMENT '版本号',
    create_id BIGINT DEFAULT 1 COMMENT '创建人id',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '修改时间',
    PRIMARY KEY (id),
    UNIQUE INDEX uk_tenant_id_role_code (tenant_id, role_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='角色表';

INSERT INTO `upm_role` (`id`, `role_code`, `role_name`, `role_desc`, `data_scope`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `expand`, `create_id`) VALUES (10, 'platformAdmin', '平台管理员', NULL, 1, 0, 1, 0, 1, 1, '2025-06-05 11:01:54.860', '2025-06-20 10:40:01.308', NULL, 1);
INSERT INTO `upm_role` (`id`, `role_code`, `role_name`, `role_desc`, `data_scope`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `expand`, `create_id`) VALUES (20, 'tenantAdmin', '租户管理员', NULL, 2, 0, 1, 0, 1, 3, '2025-06-11 11:39:18.116', '2025-06-20 10:53:07.365', NULL, 1);
INSERT INTO `upm_role` (`id`, `role_code`, `role_name`, `role_desc`, `data_scope`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `expand`, `create_id`) VALUES (30, 'deptAdmin', '部门管理员', NULL, 2, 0, 1, 0, 1, 5, '2025-06-05 11:03:13.851', '2025-06-20 13:49:48.567', NULL, 1);

-- 权限表
CREATE TABLE upm_application (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    name VARCHAR(100) NOT NULL,
    code VARCHAR(64) NOT NULL,
    icon VARCHAR(255) DEFAULT '',
    logo VARCHAR(255) DEFAULT '',
    home_url VARCHAR(500) DEFAULT '',
    sso_enabled TINYINT NOT NULL DEFAULT 0,
    sso_secret VARCHAR(512) DEFAULT NULL,
    redirect_uris TEXT,
    sso_push_url VARCHAR(500) DEFAULT '',
    secret_update_time DATETIME(3) DEFAULT NULL,
    description VARCHAR(500) DEFAULT '',
    sort_number INT NOT NULL DEFAULT 0,
    operable SMALLINT NOT NULL DEFAULT 1,
    usable SMALLINT NOT NULL DEFAULT 1,
    deleted SMALLINT NOT NULL DEFAULT 0,
    version INT NOT NULL DEFAULT 1,
    create_id BIGINT,
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3),
    CONSTRAINT uk_application_tenant_code UNIQUE (tenant_id, code, deleted)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE upm_permission (
    app_id BIGINT NOT NULL,
    id BIGINT NOT NULL COMMENT '主键ID',
    source_id BIGINT DEFAULT NULL COMMENT '租户1模板菜单ID',
    parent_id BIGINT COMMENT '父id',
    menu_icon VARCHAR(50) DEFAULT '' COMMENT 'icon',
    component VARCHAR(50) DEFAULT '' COMMENT '组件',
    cache TINYINT DEFAULT 0 COMMENT '缓存 1-是 0-否',
    link TINYINT DEFAULT 0 COMMENT '外链 1-是 0-否',
    menu_url VARCHAR(255) DEFAULT '' COMMENT '路由',
    sort_number INT COMMENT '排序',
    permission_code VARCHAR(50) DEFAULT '' COMMENT '权限编码',
    permission_name VARCHAR(100) DEFAULT '' COMMENT '权限名称',
    permission_type TINYINT COMMENT '类型 0-目录 1-菜单 2-按钮',
    operable TINYINT DEFAULT 1 COMMENT '是否可操作 1-是 0-否',
    usable TINYINT DEFAULT 1 COMMENT '是否可用 1-启用 0-禁用',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    version int DEFAULT 1 COMMENT '版本号',
    device VARCHAR(20) DEFAULT '' COMMENT '设备端',
    create_id BIGINT DEFAULT 1 COMMENT '创建人id',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '修改时间',
    PRIMARY KEY (id),
    INDEX idx_parent_id (parent_id),
    UNIQUE INDEX uk_permission_tenant_source (tenant_id, source_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='权限表';

INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (10, 0, 'carbon:align-box-bottom-right', 'system', 1, NULL, '系统管理', 0, 0, 1, 0, 1, 1, '2025-06-05 16:15:23.519', '2025-06-10 11:51:45.730', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (110, 10, 'carbon:user-profile', 'user', 40, '', '用户管理', 1, 0, 1, 0, 1, 3, '2025-06-06 14:58:09.033', '2025-06-20 09:36:09.317', 'system/user/index', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (111, 110, NULL, NULL, 1, 'system:user:list', '列表', 2, 0, 1, 0, 1, 5, '2025-06-06 15:08:56.687', '2025-06-20 09:36:09.687', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (112, 110, NULL, NULL, 2, 'system:user:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:09.818', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (113, 110, NULL, NULL, 3, 'system:user:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:09.937', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (114, 110, NULL, NULL, 4, 'system:user:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:10.048', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (115, 110, NULL, NULL, 5, 'system:user:dataScope', '数据权限', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:10.165', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (116, 110, NULL, NULL, 6, 'system:user:updatePwd', '重置密码', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:10.165', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (117, 110, NULL, NULL, 7, 'system:user:unlock', '解除登录锁定', 2, 1, 1, 0, 1, 1, '2026-09-29 00:00:00.000', '2026-09-29 00:00:00.000', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (118, 110, NULL, NULL, 8, 'system:user:batch:add', '批量新增', 2, 1, 1, 0, 1, 1, '2026-09-30 00:00:00.000', '2026-09-30 00:00:00.000', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (120, 10, 'ic:sharp-menu', 'menu', 20, '', '菜单管理', 1, 0, 1, 0, 1, 1, '2025-06-09 13:35:10.730', '2025-06-20 09:36:10.268', 'system/menu/index', 1, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (121, 120, NULL, NULL, 1, 'system:menu:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:10.402', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (122, 120, NULL, NULL, 2, 'system:menu:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:43.538', '2025-06-20 09:36:10.535', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (123, 120, NULL, NULL, 3, 'system:menu:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:05:08.738', '2025-06-20 09:36:10.676', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (124, 120, NULL, NULL, 4, 'system:menu:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:10.787', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (130, 10, 'mingcute:department-line', 'dept', 50, '', '部门管理', 1, 0, 1, 0, 1, 1, '2025-06-09 14:44:48.238', '2025-06-20 09:36:11.132', 'system/dept/index', 1, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (131, 130, NULL, NULL, 1, 'system:dept:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.239', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (132, 130, NULL, NULL, 2, 'system:dept:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.299', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (133, 130, NULL, NULL, 3, 'system:dept:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.419', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (134, 130, NULL, NULL, 4, 'system:dept:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.584', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, `app_id`) VALUES (196, 130, 5, 'system:dept:leader:edit', '设置主管', 2, 1, 1, 0, 1, 1, CURRENT_TIMESTAMP(3), CURRENT_TIMESTAMP(3), '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (140, 10, 'carbon:align-vertical-center', 'post', 60, '', '岗位管理', 1, 0, 1, 0, 1, 2, '2025-06-10 10:49:45.307', '2025-06-20 09:36:11.655', 'system/post/index', 1, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (141, 140, NULL, NULL, 1, 'system:position:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.746', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (142, 140, NULL, NULL, 2, 'system:position:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.830', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (143, 140, NULL, NULL, 3, 'system:position:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.908', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (144, 140, NULL, NULL, 4, 'system:position:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.998', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (150, 10, 'carbon:workspace', 'tenant', 10, '', '租户管理', 1, 0, 1, 0, 1, 3, '2025-06-10 15:34:04.749', '2025-06-20 09:36:12.088', 'system/tenant/index', 1, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (151, 150, NULL, NULL, 1, 'system:tenant:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.165', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (152, 150, NULL, NULL, 2, 'system:tenant:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.232', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (153, 150, NULL, NULL, 3, 'system:tenant:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.308', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (154, 150, NULL, NULL, 4, 'system:tenant:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.377', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (195, 150, NULL, 5, 'system:tenant:sync', '同步应用菜单', 2, 1, 1, 0, 1, 1, '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (160, 10, 'carbon:scis-control-tower', 'role', 30, '', '角色管理', 1, 0, 1, 0, 1, 3, '2025-06-10 15:45:32.109', '2025-06-20 09:36:12.466', 'system/role/index', 1, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (161, 160, NULL, NULL, 1, 'system:role:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.586', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (162, 160, NULL, NULL, 2, 'system:role:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.650', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (163, 160, NULL, NULL, 3, 'system:role:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.741', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (164, 160, NULL, NULL, 4, 'system:role:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.868', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (165, 160, NULL, NULL, 5, 'system:role:bindUser', '分配用户', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.944', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (166, 160, NULL, NULL, 6, 'system:role:permission', '授权', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.944', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (170, 10, 'material-symbols:logo-dev-outline', 'log', 70, NULL, '日志管理', 1, 0, 1, 0, 1, 2, '2025-06-16 16:29:04.538', '2025-06-20 09:36:13.033', 'system/log/index', 1, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `create_time`, `update_time`, `component`, `cache`, `link`, `device`, `create_id`, app_id) VALUES (171, 170, NULL, NULL, 1, 'system:log:list', '列表', 2, 0, 1, 0, 1, 6, '2025-06-16 16:29:54.313', '2025-06-20 09:36:13.108', '', 0, 0, 'web', 1, 1);
INSERT INTO `upm_permission` (`id`, `parent_id`, `menu_icon`, `component`, `cache`, `link`, `menu_url`, `sort_number`, `permission_code`, `permission_name`, `permission_type`, `operable`, `usable`, `deleted`, `tenant_id`, `version`, `device`, `create_id`, `create_time`, `update_time`, app_id) VALUES (180, 10, 'carbon:doc', '', 0, 1, 'http://localhost:9003/doc.html', 80, '', '接口文档', 1, 1, 1, 0, 1, 48, 'web', 10, '2025-07-02 15:47:00.771', '2026-01-23 16:05:44.405', 1);

-- 角色权限关联表
CREATE TABLE upm_role_permission (
    role_id BIGINT NOT NULL COMMENT '角色id',
    permission_id BIGINT NOT NULL COMMENT '权限id',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    device VARCHAR(20) DEFAULT '' COMMENT '设备端',
    INDEX idx_role_id (role_id),
    UNIQUE INDEX uk_role_permission (role_id, permission_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='角色权限关联表';

INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 10, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 110, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 111, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 112, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 113, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 114, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 115, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 116, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 117, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 118, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 120, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 121, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 122, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 123, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 124, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 130, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 131, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 132, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 133, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 134, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 196, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 140, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 141, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 142, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 143, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 144, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 150, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 151, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 152, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 153, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 154, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 195, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 160, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 161, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 162, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 163, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 164, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 165, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 166, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 170, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 171, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (10, 180, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 10, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 110, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 111, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 112, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 113, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 114, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 115, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 116, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 117, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 118, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 130, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 131, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 132, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 133, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 134, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 196, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 140, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 141, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 142, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 143, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 144, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 160, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 161, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 162, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 163, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 164, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 165, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 166, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 170, 1, 'web');
INSERT INTO `upm_role_permission` (`role_id`, `permission_id`, `tenant_id`, `device`) VALUES (20, 171, 1, 'web');

-- 日志表
CREATE TABLE upm_log (
    id BIGINT NOT NULL COMMENT '主键ID',
    module VARCHAR(50) COMMENT '模块',
    action VARCHAR(50) COMMENT '动作 增删改',
    success TINYINT COMMENT '是否成功 1-是 0-否',
    create_id BIGINT DEFAULT NULL COMMENT '操作人用户ID',
    create_name VARCHAR(50) DEFAULT NULL COMMENT '操作人姓名快照',
    method VARCHAR(255) COMMENT '请求方法',
    params TEXT COMMENT '请求参数',
    ip VARCHAR(20) COMMENT '请求ip',
    region VARCHAR(30),
    duration int COMMENT '耗时 毫秒',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    dept_id BIGINT COMMENT '部门ID',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    stack_trace TEXT COMMENT '异常堆栈',
    PRIMARY KEY (id),
    INDEX idx_create_time (create_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='日志表';

-- 角色部门关联表
CREATE TABLE upm_role_dept (
    role_id BIGINT NOT NULL COMMENT '角色ID',
    dept_id BIGINT NOT NULL COMMENT '部门ID',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    INDEX idx_role_id (role_id),
    UNIQUE INDEX uk_role_dept (role_id, dept_id) COMMENT '角色和部门关联唯一索引'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='角色部门关联表';

-- 用户角色关联表
CREATE TABLE upm_user_role (
    user_id BIGINT NOT NULL COMMENT '用户ID',
    role_id BIGINT NOT NULL COMMENT '角色ID',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    INDEX idx_user_id (user_id),
    INDEX idx_role_id (role_id),
    UNIQUE INDEX uk_user_role (user_id, role_id) COMMENT '用户和角色关联唯一索引'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='用户角色关联表';

INSERT INTO `upm_user_role` (`user_id`, `role_id`, `tenant_id`) VALUES (10, 10, 1);

-- 用户第三方关联表
CREATE TABLE upm_user_third (
    id BIGINT NOT NULL COMMENT '主键ID',
    user_id BIGINT NOT NULL COMMENT '用户ID',
  	platform varchar(30) DEFAULT 'wx' COMMENT '平台',
    open_id varchar(128) DEFAULT NULL COMMENT 'openId',
    union_id varchar(128) DEFAULT NULL COMMENT 'unionId',
    session_key varchar(100) DEFAULT '' COMMENT 'sessionKey',
    expand varchar(1000) DEFAULT '' COMMENT '扩展字段',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '修改时间',
    PRIMARY KEY (id),
    UNIQUE INDEX uk_user_third_user_platform (tenant_id, user_id, platform),
    UNIQUE INDEX uk_user_third_union_platform (tenant_id, platform, union_id),
    UNIQUE INDEX uk_user_third_open_platform (tenant_id, platform, open_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='用户第三方关联表';

-- 第三方认证平台配置表
CREATE TABLE upm_third_auth_config (
    external_org_id VARCHAR(100) COMMENT '外部企业标识',
    sync_enabled TINYINT NOT NULL DEFAULT 0 COMMENT '启用通讯录同步',
    sync_config TEXT COMMENT '最近同步选项，不含密码',
    id BIGINT NOT NULL COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '租户ID',
    platform VARCHAR(30) NOT NULL COMMENT '第三方认证平台编码',
    client_id VARCHAR(255) DEFAULT '' COMMENT '第三方平台Client ID或AppKey',
    client_secret VARCHAR(512) DEFAULT '' COMMENT '第三方平台Client Secret或AppSecret',
    redirect_uri VARCHAR(500) DEFAULT '' COMMENT '第三方平台授权回调地址',
    scopes VARCHAR(1000) DEFAULT '' COMMENT '授权范围，多个以英文逗号分隔',
    description VARCHAR(500) DEFAULT '' COMMENT '配置说明',
    operable TINYINT NOT NULL DEFAULT 1 COMMENT '是否可操作 1-是 0-否',
    usable TINYINT NOT NULL DEFAULT 0 COMMENT '是否启用 1-启用 0-停用',
    deleted TINYINT NOT NULL DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本号',
    create_id BIGINT DEFAULT NULL COMMENT '创建人ID',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    PRIMARY KEY (id),
    UNIQUE INDEX uk_third_auth_tenant_platform (tenant_id, platform, deleted)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='第三方认证平台配置表';

-- 租户表
CREATE TABLE upm_tenant (
    id BIGINT AUTO_INCREMENT COMMENT '主键ID，自增',
    name VARCHAR(30) NOT NULL COMMENT '租户名称',
    code VARCHAR(30) NOT NULL COMMENT '租户编码',
    description VARCHAR(500) DEFAULT '' COMMENT '租户描述',
    expand VARCHAR(1000) DEFAULT '' COMMENT '扩展字段',
    operable TINYINT DEFAULT 1 COMMENT '是否可操作 1-是 0-否',
    usable TINYINT DEFAULT 1 COMMENT '是否可用 1-启用 0-禁用',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    version int DEFAULT 1 COMMENT '版本号',
    create_time DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    update_time DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (id),
    INDEX idx_code (code) COMMENT '租户编码索引'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='租户表';

INSERT INTO `upm_tenant` (`id`, `name`, `code`, `description`, `expand`, `operable`, `usable`, `deleted`, `version`, `create_time`, `update_time`) VALUES (1, '默认租户', 'yilers.com', '默认租户', '{\"logo\":\"https://files.authing.co/user-contents/photos/b97119c3-5772-4a2d-804b-b9727c4cd124.png\",\"name\":\"UPM\"}', 0, 1, 0, 1, '2025-06-09 15:48:25', '2026-01-23 15:51:35');

-- 租户账号密码登录策略表（物理删除；无记录表示不限制）
CREATE TABLE upm_tenant_login_policy (
    id BIGINT NOT NULL COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '租户ID',
    max_failures INT NOT NULL DEFAULT 3 COMMENT '统计周期内最大连续失败次数',
    failure_window_minutes INT NOT NULL DEFAULT 10 COMMENT '失败统计周期，单位分钟',
    lock_duration_minutes INT NOT NULL DEFAULT 10 COMMENT '账号锁定时长，单位分钟',
    mfa_policy VARCHAR(24) NOT NULL DEFAULT 'OPTIONAL' COMMENT '双因素认证策略 OPTIONAL / ADMIN_REQUIRED / ALL_REQUIRED',
    mfa_max_failures INT NOT NULL DEFAULT 5 COMMENT '二次验证连续失败上限',
    mfa_lock_minutes INT NOT NULL DEFAULT 10 COMMENT '二次验证锁定分钟数',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本号',
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    PRIMARY KEY (id),
    UNIQUE INDEX uk_tenant_login_policy_tenant (tenant_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='租户账号密码登录策略表';

INSERT INTO upm_tenant_login_policy
    (id, tenant_id, max_failures, failure_window_minutes, lock_duration_minutes, version)
VALUES (1, 1, 3, 10, 10, 1);

-- 设备表
CREATE TABLE upm_device (
    id BIGINT AUTO_INCREMENT COMMENT '主键ID，自增',
    name VARCHAR(30) NOT NULL COMMENT '名称',
    code VARCHAR(30) NOT NULL COMMENT '编码',
    description VARCHAR(500) DEFAULT '' COMMENT '描述',
    expand VARCHAR(1000) DEFAULT '' COMMENT '扩展字段',
    operable TINYINT DEFAULT 1 COMMENT '是否可操作 1-是 0-否',
    usable TINYINT DEFAULT 1 COMMENT '是否可用 1-启用 0-禁用',
    deleted TINYINT DEFAULT 0 COMMENT '是否删除 1-是 0-否',
    version int DEFAULT 1 COMMENT '版本号',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    create_time DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    update_time DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (id),
    INDEX idx_code (code) COMMENT '编码索引'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='设备表';

INSERT INTO `upm_device` (`id`, `name`, `code`, `description`, `expand`, `operable`, `usable`, `deleted`, `version`, `tenant_id`, `create_time`, `update_time`) VALUES (10, 'web端', 'web', '', '', 0, 1, 0, 1, 1, '2025-06-11 09:13:35', '2025-06-11 09:13:35');
INSERT INTO `upm_device` (`id`, `name`, `code`, `description`, `expand`, `operable`, `usable`, `deleted`, `version`, `tenant_id`, `create_time`, `update_time`) VALUES (20, 'app端', 'app', '', '', 0, 1, 0, 1, 1, '2026-01-23 15:05:36', '2026-01-23 15:05:36');

-- 用户仅自己数据权限
CREATE TABLE upm_user_data_scope (
    user_id BIGINT NOT NULL COMMENT '用户ID',
    interface_path VARCHAR(100) NOT NULL COMMENT '接口路径',
    data_scope TINYINT DEFAULT 1 COMMENT '数据权限类型 1-全部 2-本部门及以下 3-本部门 4-自定义部门 5-仅自己',
    expand VARCHAR(500) DEFAULT '' COMMENT '扩展字段',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    INDEX idx_user_id (user_id),
    UNIQUE INDEX uk_user_interface (user_id, interface_path)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='用户-数据权限';

CREATE TABLE upm_dept_leader (
    id             BIGINT COMMENT '主键ID',
    dept_id        BIGINT NOT NULL COMMENT '部门ID',
    user_id        BIGINT NOT NULL COMMENT '主管员工ID',
    leader_type    TINYINT NOT NULL DEFAULT 1 COMMENT '主管类型 1-主管 2-副主管',
    remark         VARCHAR(50) DEFAULT '' COMMENT '备注',
    start_date     DATE NOT NULL COMMENT '任职开始日期',
    end_date       DATE DEFAULT NULL COMMENT '任职结束日期（不包含当天）, NULL表示仍在任',
    tenant_id BIGINT DEFAULT 1 COMMENT '租户ID',
    create_time    DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time    DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    PRIMARY KEY (id),
    INDEX idx_dept_leader_dept (tenant_id, dept_id, end_date),
    INDEX idx_dept_leader_user (tenant_id, user_id, end_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='部门主管配置';

-- 基础管理平台及应用管理初始菜单（仅新库使用）。
INSERT INTO upm_application (id, tenant_id, name, code, icon, description, sort_number, operable, usable, deleted, version)
SELECT id, id, '基础管理平台', 'infra', 'lucide:shield-check', '内置租户、用户、角色、菜单等基础管理功能', 0, 0, 1, 0, 1
FROM upm_tenant;

INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, menu_url, component, menu_icon, sort_number, device, operable, usable, deleted, version)
VALUES (185, 10, 1, 1, '应用管理', 1, 'application', 'system/application/index', 'lucide:app-window', 15, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code, sort_number, device, operable, usable, deleted, version)
VALUES (186, 185, 1, 1, '列表', 2, 'system:application:list', 1, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code, sort_number, device, operable, usable, deleted, version)
VALUES (187, 185, 1, 1, '新增', 2, 'system:application:add', 2, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code, sort_number, device, operable, usable, deleted, version)
VALUES (188, 185, 1, 1, '修改', 2, 'system:application:edit', 3, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code, sort_number, device, operable, usable, deleted, version)
VALUES (189, 185, 1, 1, '启停', 2, 'system:application:usable', 4, 'web', 1, 1, 0, 1);
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 185, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 186, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 187, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 188, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 189, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 185, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 186, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 187, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 188, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 189, 1, 'web');

-- 第三方认证配置菜单及按钮。
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, menu_url, component, menu_icon, sort_number, device, operable, usable, deleted, version)
VALUES (190, 10, 1, 1, '第三方认证', 1, 'third-auth', 'system/third-auth/index', 'simple-icons:authy', 16, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code, sort_number, device, operable, usable, deleted, version)
VALUES (191, 190, 1, 1, '列表', 2, 'system:thirdAuth:list', 1, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code, sort_number, device, operable, usable, deleted, version)
VALUES (192, 190, 1, 1, '新增', 2, 'system:thirdAuth:add', 2, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code, sort_number, device, operable, usable, deleted, version)
VALUES (193, 190, 1, 1, '修改', 2, 'system:thirdAuth:edit', 3, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code, sort_number, device, operable, usable, deleted, version)
VALUES (194, 190, 1, 1, '启停', 2, 'system:thirdAuth:usable', 4, 'web', 1, 1, 0, 1);
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 190, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 191, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 192, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 193, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 194, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 190, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 191, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 192, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 193, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 194, 1, 'web');
-- Flow 定义管理：流程页面接入后直接显示菜单。
INSERT INTO upm_permission
    (id, parent_id, app_id, tenant_id, permission_name, permission_type, menu_url, menu_icon, component,
     sort_number, device, operable, usable, deleted, version)
VALUES
    (197, 0, 1, 1, 'OA审批', 0, 'flow', 'lucide:workflow', '', 2, 'web', 1, 1, 0, 1),
    (198, 197, 1, 1, '流程定义', 1, 'definition', 'lucide:git-branch', 'flow/definition/index', 1, 'web', 1, 1, 0, 1);
INSERT INTO upm_permission
    (id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code,
     sort_number, device, operable, usable, deleted, version)
VALUES
    (199, 198, 1, 1, '列表', 2, 'flow:definition:list', 1, 'web', 1, 1, 0, 1),
    (200, 198, 1, 1, '新增及复制', 2, 'flow:definition:add', 2, 'web', 1, 1, 0, 1),
    (201, 198, 1, 1, '修改', 2, 'flow:definition:edit', 3, 'web', 1, 1, 0, 1),
    (202, 198, 1, 1, '发布及取消发布', 2, 'flow:definition:publish', 4, 'web', 1, 1, 0, 1),
    (203, 198, 1, 1, '删除', 2, 'flow:definition:delete', 5, 'web', 1, 1, 0, 1);
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device)
SELECT r.id, p.id, 1, 'web' FROM upm_role r CROSS JOIN upm_permission p
WHERE r.id IN (10, 20) AND p.id BETWEEN 197 AND 203;
CREATE INDEX idx_permission_app_device ON upm_permission (tenant_id, app_id, device, parent_id);

-- Warm-Flow v1.8.9 原生流程表；来源：Dromara/warm-flow v1.8.9 官方 MySQL 全量脚本。
-- 仅创建引擎七张 flow_ 表；项目自有扩展表使用 flow_ext_ 前缀。
CREATE TABLE `flow_definition`
(
    `id`              bigint          NOT NULL COMMENT '主键id',
    `flow_code`       varchar(40)     NOT NULL COMMENT '流程编码',
    `flow_name`       varchar(100)    NOT NULL COMMENT '流程名称',
    `model_value`            varchar(40)     NOT NULL DEFAULT 'CLASSICS' COMMENT '设计器模型（CLASSICS经典模型 MIMIC仿钉钉模型）',
    `category`        varchar(100)             DEFAULT NULL COMMENT '流程类别',
    `version`         varchar(20)     NOT NULL COMMENT '流程版本',
    `is_publish`      tinyint(1)      NOT NULL DEFAULT '0' COMMENT '是否发布（0未发布 1已发布 9失效）',
    `form_custom`     char(1)                  DEFAULT 'N' COMMENT '审批表单是否自定义（Y是 N否）',
    `form_path`       varchar(100)             DEFAULT NULL COMMENT '审批表单路径',
    `activity_status` tinyint(1)      NOT NULL DEFAULT '1' COMMENT '流程激活状态（0挂起 1激活）',
    `listener_type`   varchar(100)             DEFAULT NULL COMMENT '监听器类型',
    `listener_path`   varchar(400)             DEFAULT NULL COMMENT '监听器路径',
    `ext`             varchar(500)             DEFAULT NULL COMMENT '业务详情 存业务表对象json字符串',
    `create_time`     datetime                 DEFAULT NULL COMMENT '创建时间',
    `create_by`       varchar(64)          DEFAULT '' COMMENT '创建人',
    `update_time`     datetime                 DEFAULT NULL COMMENT '更新时间',
    `update_by`       varchar(64)          DEFAULT '' COMMENT '更新人',
    `del_flag`        char(1)                  DEFAULT '0' COMMENT '删除标志',
    `tenant_id`       varchar(40)              DEFAULT NULL COMMENT '租户id',
    PRIMARY KEY (`id`) USING BTREE
) ENGINE = InnoDB COMMENT ='流程定义表';

CREATE TABLE `flow_node`
(
    `id`              bigint        NOT NULL COMMENT '主键id',
    `node_type`       tinyint(1)      NOT NULL COMMENT '节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）',
    `definition_id`   bigint          NOT NULL COMMENT '流程定义id',
    `node_code`       varchar(100)    NOT NULL COMMENT '流程节点编码',
    `node_name`       varchar(100)  DEFAULT NULL COMMENT '流程节点名称',
    `permission_flag` varchar(200)  DEFAULT NULL COMMENT '权限标识（权限类型:权限标识，可以多个，用@@隔开)',
    `node_ratio`      varchar(200) DEFAULT NULL COMMENT '流程签署比例值',
    `coordinate`      varchar(100)  DEFAULT NULL COMMENT '坐标',
    `any_node_skip`   varchar(100)  DEFAULT NULL COMMENT '任意结点跳转',
    `listener_type`   varchar(100)  DEFAULT NULL COMMENT '监听器类型',
    `listener_path`   varchar(400)  DEFAULT NULL COMMENT '监听器路径',
    `form_custom`     char(1)       DEFAULT 'N' COMMENT '审批表单是否自定义（Y是 N否）',
    `form_path`       varchar(100)  DEFAULT NULL COMMENT '审批表单路径',
    `version`         varchar(20)     NOT NULL COMMENT '版本',
    `create_time`     datetime      DEFAULT NULL COMMENT '创建时间',
    `create_by`       varchar(64)          DEFAULT '' COMMENT '创建人',
    `update_time`     datetime      DEFAULT NULL COMMENT '更新时间',
    `update_by`       varchar(64)          DEFAULT '' COMMENT '更新人',
    `ext`             text          COMMENT '节点扩展属性',
    `del_flag`        char(1)       DEFAULT '0' COMMENT '删除标志',
    `tenant_id`       varchar(40)   DEFAULT NULL COMMENT '租户id',
    PRIMARY KEY (`id`) USING BTREE
) ENGINE = InnoDB COMMENT ='流程节点表';

CREATE TABLE `flow_skip`
(
    `id`             bigint       NOT NULL COMMENT '主键id',
    `definition_id`  bigint          NOT NULL COMMENT '流程定义id',
    `now_node_code`  varchar(100)    NOT NULL COMMENT '当前流程节点的编码',
    `now_node_type`  tinyint(1)   DEFAULT NULL COMMENT '当前节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）',
    `next_node_code` varchar(100)    NOT NULL COMMENT '下一个流程节点的编码',
    `next_node_type` tinyint(1)   DEFAULT NULL COMMENT '下一个节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）',
    `skip_name`      varchar(100) DEFAULT NULL COMMENT '跳转名称',
    `skip_type`      varchar(40)  DEFAULT NULL COMMENT '跳转类型（PASS审批通过 REJECT退回）',
    `skip_condition` varchar(200) DEFAULT NULL COMMENT '跳转条件',
    `coordinate`     varchar(100) DEFAULT NULL COMMENT '坐标',
    `create_time`    datetime     DEFAULT NULL COMMENT '创建时间',
    `create_by`       varchar(64)          DEFAULT '' COMMENT '创建人',
    `update_time`    datetime     DEFAULT NULL COMMENT '更新时间',
    `update_by`       varchar(64)          DEFAULT '' COMMENT '更新人',
    `del_flag`       char(1)      DEFAULT '0' COMMENT '删除标志',
    `tenant_id`      varchar(40)  DEFAULT NULL COMMENT '租户id',
    PRIMARY KEY (`id`) USING BTREE
) ENGINE = InnoDB COMMENT ='节点跳转关联表';

CREATE TABLE `flow_instance`
(
    `id`              bigint      NOT NULL COMMENT '主键id',
    `definition_id`   bigint      NOT NULL COMMENT '对应flow_definition表的id',
    `business_id`     varchar(40) NOT NULL COMMENT '业务id',
    `node_type`       tinyint(1)  NOT NULL COMMENT '节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）',
    `node_code`       varchar(40) NOT NULL COMMENT '流程节点编码',
    `node_name`       varchar(100)         DEFAULT NULL COMMENT '流程节点名称',
    `variable`        text COMMENT '任务变量',
    `flow_status`     varchar(20) NOT NULL COMMENT '流程状态（0待提交 1审批中 2审批通过 4终止 5作废 6撤销 8已完成 9已退回 10失效 11拿回）',
    `activity_status` tinyint(1)  NOT NULL DEFAULT '1' COMMENT '流程激活状态（0挂起 1激活）',
    `def_json`        text COMMENT '流程定义json',
    `create_time`     datetime             DEFAULT NULL COMMENT '创建时间',
    `create_by`       varchar(64)          DEFAULT '' COMMENT '创建人',
    `update_time`     datetime             DEFAULT NULL COMMENT '更新时间',
    `update_by`       varchar(64)          DEFAULT '' COMMENT '更新人',
    `ext`             varchar(500)         DEFAULT NULL COMMENT '扩展字段，预留给业务系统使用',
    `del_flag`        char(1)              DEFAULT '0' COMMENT '删除标志',
    `tenant_id`       varchar(40)          DEFAULT NULL COMMENT '租户id',
    PRIMARY KEY (`id`) USING BTREE
) ENGINE = InnoDB COMMENT ='流程实例表';

CREATE TABLE `flow_task`
(
    `id`            bigint       NOT NULL COMMENT '主键id',
    `definition_id` bigint       NOT NULL COMMENT '对应flow_definition表的id',
    `instance_id`   bigint       NOT NULL COMMENT '对应flow_instance表的id',
    `node_code`     varchar(100) NOT NULL COMMENT '节点编码',
    `node_name`     varchar(100) DEFAULT NULL COMMENT '节点名称',
    `node_type`     tinyint(1)   NOT NULL COMMENT '节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）',
    `flow_status`     varchar(20) NOT NULL COMMENT '流程状态（0待提交 1审批中 2审批通过 4终止 5作废 6撤销 8已完成 9已退回 10失效 11拿回）',
    `form_custom`   char(1)      DEFAULT 'N' COMMENT '审批表单是否自定义（Y是 N否）',
    `form_path`     varchar(100) DEFAULT NULL COMMENT '审批表单路径',
    `create_time`   datetime     DEFAULT NULL COMMENT '创建时间',
    `create_by`       varchar(64)          DEFAULT '' COMMENT '创建人',
    `update_time`   datetime     DEFAULT NULL COMMENT '更新时间',
    `update_by`       varchar(64)          DEFAULT '' COMMENT '更新人',
    `del_flag`      char(1)      DEFAULT '0' COMMENT '删除标志',
    `tenant_id`     varchar(40)  DEFAULT NULL COMMENT '租户id',
    PRIMARY KEY (`id`) USING BTREE
) ENGINE = InnoDB COMMENT ='待办任务表';

CREATE TABLE `flow_his_task`
(
    `id`               bigint(20)                   NOT NULL COMMENT '主键id',
    `definition_id`    bigint(20)                   NOT NULL COMMENT '对应flow_definition表的id',
    `instance_id`      bigint(20)                   NOT NULL COMMENT '对应flow_instance表的id',
    `task_id`          bigint(20)                   NOT NULL COMMENT '对应flow_task表的id',
    `node_code`        varchar(100)                 DEFAULT NULL COMMENT '开始节点编码',
    `node_name`        varchar(100)                 DEFAULT NULL COMMENT '开始节点名称',
    `node_type`        tinyint(1)                   DEFAULT NULL COMMENT '开始节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）',
    `target_node_code` varchar(200)                 DEFAULT NULL COMMENT '目标节点编码',
    `target_node_name` varchar(200)                 DEFAULT NULL COMMENT '结束节点名称',
    `approver`         varchar(40)                  DEFAULT NULL COMMENT '审批人',
    `cooperate_type`   tinyint(1)                   NOT NULL DEFAULT '0' COMMENT '协作方式(1审批 2转办 3委派 4会签 5票签 6加签 7减签)',
    `collaborator`     varchar(500)                  DEFAULT NULL COMMENT '协作人',
    `skip_type`        varchar(10)                  NOT NULL COMMENT '流转类型（PASS通过 REJECT退回 NONE无动作）',
    `flow_status`      varchar(20)                  NOT NULL COMMENT '流程状态（0待提交 1审批中 2审批通过 4终止 5作废 6撤销 8已完成 9已退回 10失效 11拿回）',
    `form_custom`      char(1)                      DEFAULT 'N' COMMENT '审批表单是否自定义（Y是 N否）',
    `form_path`        varchar(100)                 DEFAULT NULL COMMENT '审批表单路径',
    `message`          varchar(500)                 DEFAULT NULL COMMENT '审批意见',
    `variable`         TEXT                         DEFAULT NULL COMMENT '任务变量',
    `ext`              TEXT                         DEFAULT NULL COMMENT '业务详情 存业务表对象json字符串',
    `create_time`      datetime                     DEFAULT NULL COMMENT '任务开始时间',
    `update_time`      datetime                     DEFAULT NULL COMMENT '审批完成时间',
    `del_flag`         char(1)                      DEFAULT '0' COMMENT '删除标志',
    `tenant_id`        varchar(40)                  DEFAULT NULL COMMENT '租户id',
    PRIMARY KEY (`id`) USING BTREE
) ENGINE = InnoDB COMMENT ='历史任务记录表';


CREATE TABLE `flow_user`
(
    `id`           bigint      NOT NULL COMMENT '主键id',
    `type`         char(1)         NOT NULL COMMENT '人员类型（1待办任务的审批人权限 2待办任务的转办人权限 3待办任务的委托人权限）',
    `processed_by` varchar(80) DEFAULT NULL COMMENT '权限人',
    `associated`   bigint          NOT NULL COMMENT '任务表id',
    `create_time`  datetime    DEFAULT NULL COMMENT '创建时间',
    `create_by`    varchar(80) DEFAULT NULL COMMENT '创建人',
    `update_time`  datetime    DEFAULT NULL COMMENT '更新时间',
    `update_by`       varchar(64)          DEFAULT '' COMMENT '创建人',
    `del_flag`     char(1)     DEFAULT '0' COMMENT '删除标志',
    `tenant_id`    varchar(40) DEFAULT NULL COMMENT '租户id',
    PRIMARY KEY (`id`) USING BTREE,
    KEY `user_processed_type` (`processed_by`, `type`),
    KEY `user_associated` (`associated`) USING BTREE
) ENGINE = InnoDB COMMENT ='流程用户表';

-- 审批中心第一批：待办、已办、我发起的及查询索引。仅执行一次。
-- 前置：已完成20261016_flow及流程定义菜单迁移；必须停写并备份。
-- 先确认租户1的infra应用下恰有一个menu_url='flow'的OA目录，
-- 且不存在flow/todo/index、flow/done/index、flow/started/index和本脚本索引。
-- ID从当前最大值后连续分配；其他租户通过“同步应用菜单”获取，不改原有记录。
CREATE TEMPORARY TABLE migration_flow_inbox_ids AS
SELECT p.id AS parent_id, p.app_id,
       (SELECT COALESCE(MAX(id), 0) FROM upm_permission) AS base_id
FROM upm_permission p
JOIN upm_application a ON a.id = p.app_id AND a.tenant_id = 1 AND a.code = 'infra' AND a.deleted = 0
WHERE p.tenant_id = 1 AND p.deleted = 0 AND p.permission_type = 0 AND p.menu_url = 'flow';

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, menu_url, menu_icon,
 component, sort_number, device, operable, usable, deleted, version)
SELECT base_id + 1, parent_id, app_id, 1, '我的待办', 1, 'todo', 'lucide:inbox', 'flow/todo/index', 2, 'web', 1, 1, 0, 1 FROM migration_flow_inbox_ids;

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, menu_url, menu_icon,
 component, sort_number, device, operable, usable, deleted, version)
SELECT base_id + 2, parent_id, app_id, 1, '我的已办', 1, 'done', 'lucide:circle-check', 'flow/done/index', 3, 'web', 1, 1, 0, 1 FROM migration_flow_inbox_ids;

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, menu_url, menu_icon,
 component, sort_number, device, operable, usable, deleted, version)
SELECT base_id + 3, parent_id, app_id, 1, '我发起的', 1, 'started', 'lucide:send', 'flow/started/index', 4, 'web', 1, 1, 0, 1 FROM migration_flow_inbox_ids;

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code,
 sort_number, device, operable, usable, deleted, version)
SELECT base_id + 4, base_id + 1, app_id, 1, '查询', 2, 'flow:task:todo', 1, 'web', 1, 1, 0, 1 FROM migration_flow_inbox_ids;

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code,
 sort_number, device, operable, usable, deleted, version)
SELECT base_id + 5, base_id + 2, app_id, 1, '查询', 2, 'flow:task:done', 1, 'web', 1, 1, 0, 1 FROM migration_flow_inbox_ids;

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code,
 sort_number, device, operable, usable, deleted, version)
SELECT base_id + 6, base_id + 3, app_id, 1, '查询', 2, 'flow:instance:mine', 1, 'web', 1, 1, 0, 1 FROM migration_flow_inbox_ids;

INSERT INTO upm_role_permission(role_id, permission_id, tenant_id, device)
SELECT r.id, p.id, 1, 'web'
FROM upm_role r CROSS JOIN upm_permission p CROSS JOIN migration_flow_inbox_ids m
WHERE r.tenant_id = 1 AND r.id IN (10, 20) AND p.id BETWEEN m.base_id + 1 AND m.base_id + 6;

DROP TABLE migration_flow_inbox_ids;

CREATE INDEX idx_flow_instance_mine ON flow_instance(tenant_id, create_by, create_time, id);
CREATE INDEX idx_flow_history_approver ON flow_his_task(tenant_id, approver, node_type, update_time, id);
CREATE INDEX idx_flow_history_instance ON flow_his_task(tenant_id, instance_id, update_time, id);
CREATE INDEX idx_flow_task_instance ON flow_task(tenant_id, instance_id);
CREATE INDEX idx_flow_user_candidate ON flow_user(tenant_id, associated, type, processed_by);

-- 审批中心第二批：通过、退回按钮。仅执行一次，前置已执行20261019_flow_inbox。
-- 停写、备份，确认模板租户1恰有一个flow/todo/index菜单，
-- 且尚无flow:task:pass、flow:task:reject权限。ID使用现有最大值后连续区间。
CREATE TEMPORARY TABLE migration_flow_task_ids AS
SELECT p.id AS parent_id, p.app_id,
       (SELECT COALESCE(MAX(id), 0) FROM upm_permission) AS base_id
FROM upm_permission p
JOIN upm_application a ON a.id = p.app_id AND a.tenant_id = 1 AND a.code = 'infra' AND a.deleted = 0
WHERE p.tenant_id = 1 AND p.deleted = 0 AND p.component = 'flow/todo/index';

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code,
 sort_number, device, operable, usable, deleted, version)
SELECT base_id + 1, parent_id, app_id, 1, '通过', 2, 'flow:task:pass', 2, 'web', 1, 1, 0, 1 FROM migration_flow_task_ids;

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code,
 sort_number, device, operable, usable, deleted, version)
SELECT base_id + 2, parent_id, app_id, 1, '退回', 2, 'flow:task:reject', 3, 'web', 1, 1, 0, 1 FROM migration_flow_task_ids;

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code,
 sort_number, device, operable, usable, deleted, version)
SELECT base_id + 3, parent_id, app_id, 1, '转办', 2, 'flow:task:transfer', 4, 'web', 1, 1, 0, 1 FROM migration_flow_task_ids;

INSERT INTO upm_permission
(id, parent_id, app_id, tenant_id, permission_name, permission_type, permission_code,
 sort_number, device, operable, usable, deleted, version)
SELECT base_id + 4, parent_id, app_id, 1, '委派', 2, 'flow:task:delegate', 5, 'web', 1, 1, 0, 1 FROM migration_flow_task_ids;

INSERT INTO upm_role_permission(role_id, permission_id, tenant_id, device)
SELECT r.id, p.id, 1, 'web'
FROM upm_role r CROSS JOIN upm_permission p CROSS JOIN migration_flow_task_ids m
WHERE r.tenant_id = 1 AND r.id IN (10, 20) AND p.id BETWEEN m.base_id + 1 AND m.base_id + 4;

DROP TABLE migration_flow_task_ids;

-- 请假申请：仅执行一次，前置已执行20261019_flow_inbox和20261019_flow_task_actions。
-- 必须停写、备份；确认尚无flow_ext_leave表、flow/leave/index菜单和flow:leave:*权限，
-- 且模板租户1的infra应用下恰有一个OA审批目录。其他租户随后同步菜单、授权并重新登录。
-- 不创建、复制或修改任何流程定义；提交时使用当前租户已发布的leave流程。
-- 请假示例业务表；与通用引擎分离，不存储重复的审批状态。
CREATE TABLE flow_ext_leave (
    id BIGINT NOT NULL COMMENT '请假申请ID',
    tenant_id VARCHAR(40) NOT NULL COMMENT '租户ID，与Flow引擎保持字符串类型',
    applicant_id VARCHAR(64) NOT NULL COMMENT '申请人用户ID',
    applicant_name VARCHAR(100) NOT NULL COMMENT '申请人姓名快照',
    leave_type VARCHAR(20) NOT NULL COMMENT 'PERSONAL事假 SICK病假 ANNUAL年假 COMP_TIME调休 OTHER其他',
    start_time DATETIME NOT NULL COMMENT '请假开始时间',
    end_time DATETIME NOT NULL COMMENT '请假结束时间',
    duration_hours DECIMAL(8,1) NOT NULL COMMENT '请假小时数，0.5的整数倍，不自动计算排班',
    reason VARCHAR(1000) NOT NULL COMMENT '请假原因，不放入流程变量',
    flow_code VARCHAR(40) NOT NULL COMMENT '绑定流程编码，默认由服务端配置为leave',
    instance_id BIGINT DEFAULT NULL COMMENT '流程实例ID，空值表示草稿',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '最后编辑或提交时间',
    PRIMARY KEY (id),
    UNIQUE KEY uk_flow_leave_instance (tenant_id, instance_id),
    KEY idx_flow_leave_mine (tenant_id, applicant_id, create_time, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='请假申请业务表';

-- 前四项按流程定义、我的待办、我的已办、我发起的排列；不改变是否可操作和授权状态。
UPDATE upm_permission SET sort_number = CASE component
    WHEN 'flow/definition/index' THEN 1 WHEN 'flow/todo/index' THEN 2
    WHEN 'flow/done/index' THEN 3 WHEN 'flow/started/index' THEN 4 END,
    version = version + 1
WHERE deleted = 0 AND permission_type = 1
  AND component IN ('flow/definition/index', 'flow/todo/index', 'flow/done/index', 'flow/started/index')
  AND EXISTS (SELECT 1 FROM upm_application a
              WHERE a.id = upm_permission.app_id AND a.tenant_id = upm_permission.tenant_id
                AND a.code = 'infra' AND a.deleted = 0);

-- 菜单ID使用当前最大值后的连续6个ID；每条INSERT只读取一次临时表，兼容MySQL 5.7。
CREATE TEMPORARY TABLE migration_flow_leave_ids AS
SELECT p.id AS parent_id, p.app_id,
       (SELECT COALESCE(MAX(id), 0) FROM upm_permission) AS base_id
FROM upm_permission p
JOIN upm_application a ON a.id = p.app_id AND a.tenant_id = 1 AND a.code = 'infra' AND a.deleted = 0
WHERE p.tenant_id = 1 AND p.deleted = 0 AND p.permission_type = 0 AND p.menu_url = 'flow';

INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,sort_number,device,operable,usable,deleted,version)
SELECT base_id+1,parent_id,app_id,1,'请假申请',1,'leave','lucide:calendar-days','flow/leave/index',5,'web',1,1,0,1
FROM migration_flow_leave_ids;

INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+2,base_id+1,app_id,1,'查询',2,'flow:leave:list',1,'web',1,1,0,1
FROM migration_flow_leave_ids;

INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+3,base_id+1,app_id,1,'新增',2,'flow:leave:add',2,'web',1,1,0,1
FROM migration_flow_leave_ids;

INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+4,base_id+1,app_id,1,'编辑草稿',2,'flow:leave:edit',3,'web',1,1,0,1
FROM migration_flow_leave_ids;

INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+5,base_id+1,app_id,1,'提交审批',2,'flow:leave:submit',4,'web',1,1,0,1
FROM migration_flow_leave_ids;

INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+6,base_id+1,app_id,1,'删除草稿',2,'flow:leave:delete',5,'web',1,1,0,1
FROM migration_flow_leave_ids;

INSERT INTO upm_role_permission(role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,1,'web'
FROM upm_role r CROSS JOIN upm_permission p CROSS JOIN migration_flow_leave_ids m
WHERE r.tenant_id=1 AND r.id IN (10,20) AND p.id BETWEEN m.base_id+1 AND m.base_id+6;
DROP TABLE migration_flow_leave_ids;

-- 自动抄送：新库全量初始化。后续升级的已有库执行20261020_flow_cc.mysql.sql。
CREATE TABLE flow_cc (
    id BIGINT NOT NULL COMMENT '雪花ID',
    tenant_id VARCHAR(40) NOT NULL COMMENT '租户ID，与Warm-Flow原生表一致',
    instance_id BIGINT NOT NULL COMMENT '流程实例ID',
    source_task_id BIGINT NOT NULL COMMENT '触发抄送的审批任务ID',
    node_code VARCHAR(100) NOT NULL COMMENT '触发节点编码快照',
    node_name VARCHAR(200) NOT NULL COMMENT '触发节点名称快照',
    recipient_id VARCHAR(40) NOT NULL COMMENT '实际接收用户ID',
    recipient_name VARCHAR(128) NOT NULL COMMENT '实际接收用户姓名快照',
    create_time DATETIME(3) NOT NULL COMMENT '抄送时间',
    read_time DATETIME(3) DEFAULT NULL COMMENT '首次查看时间',
    PRIMARY KEY (id),
    UNIQUE KEY uk_flow_cc_task_recipient (tenant_id, source_task_id, recipient_id),
    KEY idx_flow_cc_inbox (tenant_id, recipient_id, create_time, id),
    KEY idx_flow_cc_instance (tenant_id, instance_id)
) COMMENT='流程节点自动抄送接收记录';

CREATE TEMPORARY TABLE migration_flow_cc_ids AS
SELECT p.id AS parent_id, p.app_id,
       (SELECT COALESCE(MAX(id), 0) FROM upm_permission) AS base_id
FROM upm_permission p
JOIN upm_application a ON a.id=p.app_id AND a.tenant_id=1 AND a.code='infra' AND a.deleted=0
WHERE p.tenant_id=1 AND p.deleted=0 AND p.permission_type=0 AND p.menu_url='flow';
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,sort_number,device,operable,usable,deleted,version)
SELECT base_id+1,parent_id,app_id,1,'抄送我的',1,'cc','lucide:mail-check','flow/cc/index',5,'web',1,1,0,1 FROM migration_flow_cc_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+2,base_id+1,app_id,1,'查询',2,'flow:cc:list',1,'web',1,1,0,1 FROM migration_flow_cc_ids;
INSERT INTO upm_role_permission(role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,1,'web' FROM upm_role r CROSS JOIN upm_permission p CROSS JOIN migration_flow_cc_ids m
WHERE r.tenant_id=1 AND r.id IN (10,20) AND p.id BETWEEN m.base_id+1 AND m.base_id+2;
UPDATE upm_permission p SET sort_number=6
WHERE p.tenant_id=1 AND p.deleted=0 AND p.component='flow/leave/index'
  AND EXISTS (SELECT 1 FROM migration_flow_cc_ids m
              WHERE p.parent_id=m.parent_id AND p.app_id=m.app_id);
DROP TABLE migration_flow_cc_ids;

-- 申请人拿回和撤销按钮；已有数据库升级执行20261021_flow_instance_actions.mysql.sql。
CREATE TEMPORARY TABLE migration_flow_instance_action_ids AS
SELECT p.id AS parent_id,p.app_id,(SELECT COALESCE(MAX(id),0) FROM upm_permission) AS base_id
FROM upm_permission p
JOIN upm_application a ON a.id=p.app_id AND a.tenant_id=1 AND a.code='infra' AND a.deleted=0
WHERE p.tenant_id=1 AND p.deleted=0 AND p.component='flow/started/index';
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+1,parent_id,app_id,1,'拿回',2,'flow:instance:take-back',2,'web',1,1,0,1
FROM migration_flow_instance_action_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+2,parent_id,app_id,1,'撤销',2,'flow:instance:revoke',3,'web',1,1,0,1
FROM migration_flow_instance_action_ids;
INSERT INTO upm_role_permission(role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,1,'web' FROM upm_role r CROSS JOIN upm_permission p
CROSS JOIN migration_flow_instance_action_ids m
WHERE r.tenant_id=1 AND r.id IN (10,20) AND p.id BETWEEN m.base_id+1 AND m.base_id+2;
DROP TABLE migration_flow_instance_action_ids;

-- 模板租户菜单。执行前必须停写并备份，确认infra应用和系统管理目录各恰好一条，且相关权限不存在。
-- 每条插入只读取临时表一次，兼容MySQL 5.7。部分执行失败时先核验已插入记录，不要直接重跑菜单段。
CREATE TEMPORARY TABLE migration_shortlink_ids AS
SELECT p.id AS system_id, a.id AS app_id, (SELECT COALESCE(MAX(id),0) FROM upm_permission) AS base_id
FROM upm_permission p JOIN upm_application a ON a.id=p.app_id AND a.tenant_id=1 AND a.code='infra' AND a.deleted=0
WHERE p.tenant_id=1 AND p.parent_id=0 AND p.menu_url='system' AND p.device='web' AND p.deleted=0;

INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+1,system_id,app_id,1,'调用凭证',1,'api-credential','system/api-credential/index','lucide:key-round',NULL,18,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+2,base_id+1,app_id,1,'列表',2,NULL,NULL,NULL,'system:api-credential:list',1,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+3,base_id+1,app_id,1,'新增',2,NULL,NULL,NULL,'system:api-credential:add',2,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+4,base_id+1,app_id,1,'编辑及授权',2,NULL,NULL,NULL,'system:api-credential:edit',3,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+5,0,app_id,1,'短链管理',0,'shortlink',NULL,'lucide:link',NULL,4,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+6,base_id+5,app_id,1,'短链配置',1,'config','shortlink/config/index','lucide:settings-2',NULL,2,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+7,base_id+6,app_id,1,'列表',2,NULL,NULL,NULL,'shortlink:config:list',1,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+8,base_id+6,app_id,1,'新增和编辑',2,NULL,NULL,NULL,'shortlink:config:edit',2,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+9,base_id+6,app_id,1,'调用授权',2,NULL,NULL,NULL,'shortlink:config:grant',3,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+10,base_id+5,app_id,1,'短链域名',1,'domain','shortlink/domain/index','lucide:globe',NULL,1,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+11,base_id+10,app_id,1,'列表',2,NULL,NULL,NULL,'shortlink:domain:list',1,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+12,base_id+10,app_id,1,'新增和编辑',2,NULL,NULL,NULL,'shortlink:domain:edit',2,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+13,base_id+5,app_id,1,'短链列表',1,'link','shortlink/link/index','lucide:link-2',NULL,3,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+14,base_id+13,app_id,1,'列表',2,NULL,NULL,NULL,'shortlink:link:list',1,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+15,base_id+13,app_id,1,'创建',2,NULL,NULL,NULL,'shortlink:link:add',2,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+16,base_id+13,app_id,1,'续期',2,NULL,NULL,NULL,'shortlink:link:renew',3,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+17,base_id+13,app_id,1,'停用',2,NULL,NULL,NULL,'shortlink:link:disable',4,'web',1,1,0,1 FROM migration_shortlink_ids;

INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+18,base_id+13,app_id,1,'启用',2,NULL,NULL,NULL,'shortlink:link:enable',5,'web',1,1,0,1 FROM migration_shortlink_ids;
INSERT INTO upm_permission
(id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,component,menu_icon,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT base_id+19,base_id+13,app_id,1,'删除',2,NULL,NULL,NULL,'shortlink:link:delete',6,'web',1,1,0,1 FROM migration_shortlink_ids;

INSERT INTO upm_role_permission(role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,1,'web' FROM upm_role r CROSS JOIN upm_permission p CROSS JOIN migration_shortlink_ids m
WHERE r.tenant_id=1 AND r.id IN (10,20) AND p.id BETWEEN m.base_id+1 AND m.base_id+19;
DROP TABLE migration_shortlink_ids;

-- 1.2.1 字段权限迁移。执行前备份并停止写入；可重复执行。
-- 旧列权限未启用，清理其配置表；未配置限制的字段默认完整可见。
CREATE TABLE IF NOT EXISTS upm_field (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '字段目录ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    resource_code VARCHAR(80) NOT NULL COMMENT '业务资源编码',
    resource_name VARCHAR(100) NOT NULL COMMENT '业务资源名称',
    field_code VARCHAR(80) NOT NULL COMMENT '业务字段编码',
    field_name VARCHAR(100) NOT NULL COMMENT '字段显示名称',
    sort_number INT NOT NULL DEFAULT 0 COMMENT '排序',
    version INT NOT NULL DEFAULT 1,
    usable SMALLINT NOT NULL DEFAULT 1,
    operable SMALLINT NOT NULL DEFAULT 0,
    deleted SMALLINT NOT NULL DEFAULT 0,
    create_id BIGINT,
    create_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time DATETIME(3) DEFAULT CURRENT_TIMESTAMP(3),
    INDEX idx_field_resource (tenant_id, resource_code, field_code)
);
CREATE TABLE IF NOT EXISTS upm_role_field (
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    role_id BIGINT NOT NULL COMMENT '角色ID',
    field_id BIGINT NOT NULL COMMENT '字段目录ID',
    view_mode VARCHAR(20) NOT NULL COMMENT '限制方式 MASKED/HIDDEN，无记录表示完整可见',
    mask_mode VARCHAR(20) COMMENT '遮盖方式 MIDDLE/FROM_START/FROM_END',
    mask_start INT COMMENT '遮盖起始位',
    mask_end INT COMMENT '遮盖结束位',
    mask_count INT COMMENT '中间遮盖位数',
    CONSTRAINT uk_role_field UNIQUE (tenant_id, role_id, field_id)
);
SET @field_next=(SELECT COALESCE(MAX(id),0) FROM upm_field);
INSERT INTO upm_field (id,tenant_id,resource_code,resource_name,field_code,field_name)
SELECT (@field_next:=@field_next+1),t.id,'system:user','用户资料',d.code,d.label
FROM upm_tenant t CROSS JOIN (SELECT 'phone' AS code, '手机号' AS label UNION ALL SELECT 'email', '邮箱') d
WHERE t.deleted=0
AND NOT EXISTS (SELECT 1 FROM upm_field f WHERE f.tenant_id=t.id
AND f.resource_code='system:user' AND f.field_code=d.code AND f.deleted=0) ORDER BY t.id,d.code;
SET @field_menu_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);
INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@field_menu_next:=@field_menu_next+1),p.id,p.app_id,p.tenant_id,'字段权限',2,'system:role:field',8,p.device,1,1,0,1
FROM upm_permission p WHERE p.component='system/role/index' AND p.deleted=0
AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.parent_id=p.id AND x.tenant_id=p.tenant_id
AND x.app_id=p.app_id AND x.permission_code='system:role:field' AND x.deleted=0) ORDER BY p.id;
INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,p.device FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
WHERE r.role_code IN ('platformAdmin','tenantAdmin') AND r.deleted=0
AND p.permission_code='system:role:field' AND p.deleted=0
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id);
DROP TABLE IF EXISTS upm_role_column;
-- 核验：目录包含本租户system:user的phone/email；角色管理有system:role:field按钮。重新登录后授权其他角色。


-- Notice 站内消息与邮件。执行前备份并停止写入；MySQL 5.7+/PostgreSQL。

-- IF NOT EXISTS支持完整执行后的重跑；已有同名表时需核验结构，不能用于修复部分字段差异。

-- 执行期间不要并发创建菜单；新菜单使用现有最大ID后的连续区间。

CREATE TABLE IF NOT EXISTS notice_message (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    deleted SMALLINT NOT NULL DEFAULT 0 COMMENT '逻辑删除',
    create_id BIGINT NULL COMMENT '创建用户',
    create_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    title VARCHAR(200) NULL COMMENT '标题',
    content MEDIUMTEXT NULL COMMENT '正文',
    content_type VARCHAR(20) NULL COMMENT 'TEXT、HTML、MARKDOWN',
    message_type VARCHAR(30) NULL COMMENT 'ANNOUNCEMENT、APPROVAL、BUSINESS',
    business_type VARCHAR(100) NULL COMMENT '来源业务类型',
    business_id VARCHAR(128) NULL COMMENT '来源业务ID或批次号',
    request_id VARCHAR(128) NULL COMMENT '可选幂等请求号',
    target_config MEDIUMTEXT NULL COMMENT '接收范围JSON',
    recipient_snapshot LONGTEXT NULL COMMENT '发布时冻结的接收人快照，不向列表输出',
    action_url VARCHAR(1000) NULL COMMENT '站内相对跳转路径',
    publish_status VARCHAR(30) NULL COMMENT '发布状态',
    scheduled_time DATETIME(3) NULL COMMENT '计划发布时间',
    publish_time DATETIME(3) NULL COMMENT '发布完成时间',
    recipient_count BIGINT NOT NULL DEFAULT 0 COMMENT '已生成接收记录数',
    failure_reason TEXT NULL COMMENT '发布失败原因',
    lease_token VARCHAR(64) NULL COMMENT '任务处理租约标识',
    lease_until DATETIME(3) NULL COMMENT '任务租约到期时间',
    request_hash VARCHAR(64) NULL COMMENT '幂等请求内容摘要',
    UNIQUE KEY uk_notice_message_request (tenant_id, request_id),
    KEY idx_notice_message_task (publish_status, lease_until, scheduled_time),
    KEY idx_notice_message_business (tenant_id, business_type, business_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='站内消息';

CREATE TABLE IF NOT EXISTS notice_mail_config (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    deleted SMALLINT NOT NULL DEFAULT 0 COMMENT '逻辑删除',
    create_id BIGINT NULL COMMENT '创建用户',
    create_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    name VARCHAR(100) NULL COMMENT '配置名称',
    code VARCHAR(100) NOT NULL COMMENT '租户内有效配置编码',
    smtp_host VARCHAR(255) NULL COMMENT 'SMTP地址',
    smtp_port INT NULL COMMENT 'SMTP端口',
    security_mode VARCHAR(20) NULL COMMENT 'NONE、TLS、STARTTLS',
    username VARCHAR(255) NULL COMMENT 'SMTP用户名',
    password_cipher TEXT NULL COMMENT 'SMTP授权码密文，禁止回显',
    from_address VARCHAR(255) NULL COMMENT '发件邮箱',
    from_name VARCHAR(100) NULL COMMENT '发件显示名称',
    reply_to VARCHAR(255) NULL COMMENT '回复邮箱',
    usable SMALLINT NOT NULL DEFAULT 1 COMMENT '是否启用',
    description VARCHAR(500) NULL COMMENT '说明',
    active_code VARCHAR(100) GENERATED ALWAYS AS (CASE WHEN deleted=0 THEN code ELSE NULL END) VIRTUAL,
    UNIQUE KEY uk_notice_mail_config_code (tenant_id,active_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='租户SMTP发件配置';

CREATE TABLE IF NOT EXISTS notice_mail_config_grant (
    id BIGINT NOT NULL COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户',
    config_id BIGINT NOT NULL COMMENT 'SMTP发件配置ID',
    credential_id BIGINT NOT NULL COMMENT '系统调用凭证ID',
    PRIMARY KEY (id),
    UNIQUE KEY uk_notice_mail_config_grant (tenant_id,config_id,credential_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='SMTP发件配置调用授权';

CREATE TABLE IF NOT EXISTS notice_mail_template (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    deleted SMALLINT NOT NULL DEFAULT 0 COMMENT '逻辑删除',
    create_id BIGINT NULL COMMENT '创建用户',
    create_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    name VARCHAR(100) NULL COMMENT '模板名称',
    code VARCHAR(100) NOT NULL COMMENT '租户内有效模板编码',
    subject VARCHAR(500) NULL COMMENT '主题模板',
    content_type VARCHAR(20) NULL COMMENT 'HTML、TEXT、MARKDOWN',
    content MEDIUMTEXT NULL COMMENT '模板源码',
    variable_config TEXT NULL COMMENT '变量定义JSON',
    usable SMALLINT NOT NULL DEFAULT 1 COMMENT '是否启用',
    description VARCHAR(500) NULL COMMENT '说明',
    active_code VARCHAR(100) GENERATED ALWAYS AS (CASE WHEN deleted=0 THEN code ELSE NULL END) VIRTUAL,
    UNIQUE KEY uk_notice_mail_template_code (tenant_id,active_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='租户邮件模板';

CREATE TABLE IF NOT EXISTS notice_mail (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户',
    version INT NOT NULL DEFAULT 1 COMMENT '乐观锁版本',
    deleted SMALLINT NOT NULL DEFAULT 0 COMMENT '逻辑删除',
    create_id BIGINT NULL COMMENT '创建用户',
    create_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    config_id BIGINT NULL COMMENT '发件配置ID',
    template_id BIGINT NULL COMMENT '可选来源模板ID',
    subject VARCHAR(500) NULL COMMENT '主题模板快照',
    content_type VARCHAR(20) NULL COMMENT '正文格式快照',
    content MEDIUMTEXT NULL COMMENT '正文模板快照',
    variable_config TEXT NULL COMMENT '变量定义快照',
    common_params MEDIUMTEXT NULL COMMENT '公共参数JSON',
    from_address VARCHAR(255) NULL COMMENT '发件地址快照',
    from_name VARCHAR(100) NULL COMMENT '发件名称快照',
    reply_to VARCHAR(255) NULL COMMENT '回复地址快照',
    business_type VARCHAR(100) NULL COMMENT '来源业务类型',
    business_id VARCHAR(128) NULL COMMENT '来源业务ID或批次号',
    request_id VARCHAR(128) NULL COMMENT '可选幂等请求号',
    send_status VARCHAR(30) NULL COMMENT '发送状态',
    scheduled_time DATETIME(3) NULL COMMENT '计划发送时间',
    start_time DATETIME(3) NULL COMMENT '首次开始发送时间',
    finish_time DATETIME(3) NULL COMMENT '本轮处理完成时间',
    recipient_count BIGINT NOT NULL DEFAULT 0 COMMENT '收件人数',
    success_count BIGINT NOT NULL DEFAULT 0 COMMENT 'SMTP接受人数',
    failure_count BIGINT NOT NULL DEFAULT 0 COMMENT '最终失败人数',
    failure_reason TEXT NULL COMMENT '任务整体失败原因',
    lease_token VARCHAR(64) NULL COMMENT '处理租约标识',
    lease_until DATETIME(3) NULL COMMENT '处理租约到期时间',
    request_hash VARCHAR(64) NULL COMMENT '幂等请求内容摘要',
    UNIQUE KEY uk_notice_mail_request (tenant_id, request_id),
    KEY idx_notice_mail_task (send_status, lease_until, scheduled_time),
    KEY idx_notice_mail_business (tenant_id, business_type, business_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='邮件发送任务';

CREATE TABLE IF NOT EXISTS notice_message_recipient (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户',
    message_id BIGINT NOT NULL COMMENT '站内消息ID',
    user_id BIGINT NOT NULL COMMENT '接收用户ID',
    recipient_name VARCHAR(100) NULL COMMENT '接收姓名快照',
    read_time DATETIME(3) NULL COMMENT '首次阅读时间',
    removed_time DATETIME(3) NULL COMMENT '从个人列表移除时间',
    create_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    UNIQUE KEY uk_notice_message_recipient (tenant_id, message_id, user_id),
    KEY idx_notice_message_user (tenant_id, user_id, create_time, id),
    KEY idx_notice_message_unread (tenant_id, user_id, read_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='站内消息接收记录';

CREATE TABLE IF NOT EXISTS notice_mail_recipient (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户',
    mail_id BIGINT NOT NULL COMMENT '邮件任务ID',
    user_id BIGINT NULL COMMENT '可选系统用户ID',
    email VARCHAR(255) NOT NULL COMMENT '接收邮箱',
    recipient_name VARCHAR(100) NULL COMMENT '收件人名称',
    params MEDIUMTEXT NULL COMMENT '个人变量JSON快照',
    send_status VARCHAR(30) NULL COMMENT '接收记录发送状态',
    attempt_count INT NOT NULL DEFAULT 0 COMMENT '累计真实尝试次数，人工重试不清零',
    next_retry_time DATETIME(3) NULL COMMENT '下次尝试时间',
    last_attempt_time DATETIME(3) NULL COMMENT '最近尝试开始时间',
    sent_time DATETIME(3) NULL COMMENT 'SMTP接受成功时间',
    message_id VARCHAR(255) NULL COMMENT 'SMTP Message-ID',
    failure_reason TEXT NULL COMMENT '最近失败原因',
    retry_limit INT NOT NULL DEFAULT 3 COMMENT '本轮累计尝试上限，人工重试追加预算',
    create_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '创建时间',
    update_time DATETIME(3) NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '更新时间',
    UNIQUE KEY uk_notice_mail_recipient (tenant_id, mail_id, email),
    KEY idx_notice_mail_delivery (tenant_id, mail_id, send_status, next_retry_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin COMMENT='邮件收件及发送结果';


-- 为已存在租户的infra应用添加菜单；新租户继续复用现有模板复制机制。

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),0,a.id,a.tenant_id,'通知中心',0,'notice','lucide:bell','','',20,'web',1,1,0,1
FROM upm_application a WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.menu_url='notice');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'通知管理',1,'manage','lucide:send','notice/manage/index',NULL,1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='notice' WHERE a.code='infra' AND a.deleted=0 AND p.permission_type=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.menu_url='manage');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'邮件配置',1,'config','ant-design:setting-outlined','notice/config/index','notice:mail-config:list',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='notice' WHERE a.code='infra' AND a.deleted=0 AND p.permission_type=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-config:list');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'邮件模板',1,'template','lucide:panels-top-left','notice/template/index','notice:mail-template:list',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='notice' WHERE a.code='infra' AND a.deleted=0 AND p.permission_type=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-template:list');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'站内列表',2,'','','','notice:message:list',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:message:list');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'编辑站内消息',2,'','','','notice:message:edit',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:message:edit');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'发布站内消息',2,'','','','notice:message:publish',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:message:publish');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'删除站内消息',2,'','','','notice:message:delete',4,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:message:delete');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'邮件列表',2,'','','','notice:mail:list',5,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail:list');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'编辑邮件',2,'','','','notice:mail:edit',6,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail:edit');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'发送重试邮件',2,'','','','notice:mail:send',7,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail:send');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'删除邮件',2,'','','','notice:mail:delete',8,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail:delete');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'编辑邮件配置',2,'','','','notice:mail-config:edit',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='config' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/config/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-config:edit');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'删除邮件配置',2,'','','','notice:mail-config:delete',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='config' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/config/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-config:delete');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'授权发件配置',2,'','','','notice:mail-config:grant',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='config' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/config/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-config:grant');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'编辑模板',2,'','','','notice:mail-template:edit',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='template' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/template/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-template:edit');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'删除模板',2,'','','','notice:mail-template:delete',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='template' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/template/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-template:delete');

SET @notice_next=(SELECT COALESCE(MAX(id),0) FROM upm_permission);

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (@notice_next:=@notice_next+1),p.id,a.id,a.tenant_id,'测试邮件',2,'','','','notice:mail-template:test',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='template' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/template/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-template:test');

UPDATE upm_permission p JOIN upm_application a ON a.id=p.app_id
JOIN upm_application base_app ON base_app.tenant_id=1 AND base_app.code='infra' AND base_app.deleted=0
JOIN upm_permission base ON base.app_id=base_app.id AND base.tenant_id=1 AND base.device='web' AND base.deleted=0
AND ((p.permission_type=2 AND p.permission_code=base.permission_code) OR (p.permission_type<>2 AND p.menu_url=base.menu_url AND p.component=base.component AND base.permission_type=p.permission_type))
SET p.source_id=base.id WHERE a.code='infra' AND p.tenant_id<>1 AND p.source_id IS NULL AND p.deleted=0
AND ((p.menu_url='notice' AND p.permission_type=0) OR p.component IN ('notice/manage/index','notice/config/index','notice/template/index') OR p.permission_code LIKE 'notice:%');

INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,'web' FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
JOIN upm_application a ON a.id=p.app_id AND a.code='infra' AND a.deleted=0
WHERE r.deleted=0 AND r.role_code IN ('platformAdmin','tenantAdmin') AND p.deleted=0 AND p.device='web'
AND (p.permission_code LIKE 'notice:%' OR p.component IN ('notice/manage/index','notice/config/index','notice/template/index') OR p.menu_url='notice')
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id AND x.tenant_id=r.tenant_id);
-- 核验：6张notice表；infra应用通知中心、通知管理、邮件配置、邮件模板；管理员重新登录刷新权限。


-- 用户验证器绑定，解除绑定及管理员重置采用物理删除。
CREATE TABLE upm_user_mfa (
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

-- 文件服务。停写执行，先核对同名表结构。默认仅给管理员分配菜单。

-- 存储平台
CREATE TABLE IF NOT EXISTS file_platform_config (
    id BIGINT NOT NULL PRIMARY KEY COMMENT '主键ID',
    tenant_id BIGINT NOT NULL COMMENT '所属租户ID',
    name VARCHAR(80) NOT NULL COMMENT '存储平台显示名称',
    kind VARCHAR(16) NOT NULL COMMENT '存储类型，LOCAL 本地存储，S3 兼容 S3 协议的对象存储（含 RustFS）',
    access_mode VARCHAR(16) NOT NULL DEFAULT 'PRIVATE' COMMENT '文件访问方式，PRIVATE 临时授权链接，PUBLIC 公开读取',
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
    public_code VARCHAR(36) COMMENT '本地文件公开访问标识，首次分享时生成，全局唯一',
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
    UNIQUE KEY uk_file_info_public_code (public_code),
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
SELECT (@file_next:=@file_next+1),p.id,a.id,a.tenant_id,'分享文件链接',2,'','','','file:list:share',6,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:share');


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

-- 第三方组织同步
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
