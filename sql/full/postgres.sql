-- PostgreSQL 全量初始化：仅在空数据库执行一次。
-- 已包含截至2026-09-07的应用改造，不要再执行同版本增量迁移。
-- 执行前阅读 sql/README.md；已有数据库请使用 sql/migration/。
-- 系统调用凭证与短链基础表。MySQL 5.7+/PostgreSQL。
-- 仅建表，不创建凭证、不复制密钥、不修改已有数据。执行前备份。
-- IF NOT EXISTS 仅支持完整建表后的重跑，不会修复已有表的字段差异。

CREATE TABLE IF NOT EXISTS upm_api_credential (
    id BIGINT NOT NULL,
    name VARCHAR(100) NOT NULL,
    access_key VARCHAR(64) NOT NULL,
    secret_cipher VARCHAR(512) NOT NULL,
    expire_time TIMESTAMP(3) NULL,
    rate_limit INT NOT NULL DEFAULT 600,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    usable INT NOT NULL DEFAULT 1,
    operable INT NOT NULL DEFAULT 1,
    deleted INT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE (access_key)
);
COMMENT ON TABLE upm_api_credential IS '系统调用凭证';
COMMENT ON COLUMN upm_api_credential.id IS '主键ID';
COMMENT ON COLUMN upm_api_credential.name IS '凭证名称';
COMMENT ON COLUMN upm_api_credential.access_key IS '全局唯一的公开调用标识';
COMMENT ON COLUMN upm_api_credential.secret_cipher IS '加密保存的调用密钥，禁止向列表和日志输出';
COMMENT ON COLUMN upm_api_credential.expire_time IS '失效时间，空表示长期有效';
COMMENT ON COLUMN upm_api_credential.rate_limit IS '每分钟允许调用次数';
COMMENT ON COLUMN upm_api_credential.tenant_id IS '所属租户，必须来自可信上下文';
COMMENT ON COLUMN upm_api_credential.version IS '乐观锁版本';
COMMENT ON COLUMN upm_api_credential.usable IS '是否启用，1启用0停用';
COMMENT ON COLUMN upm_api_credential.operable IS '是否允许操作';
COMMENT ON COLUMN upm_api_credential.deleted IS '逻辑删除，删除不释放唯一标识';
COMMENT ON COLUMN upm_api_credential.create_id IS '用户创建人，系统调用为空';
COMMENT ON COLUMN upm_api_credential.create_time IS '创建时间';
COMMENT ON COLUMN upm_api_credential.update_time IS '修改时间，由应用更新';

CREATE TABLE IF NOT EXISTS upm_api_credential_permission (
    id BIGINT NOT NULL,
    credential_id BIGINT NOT NULL,
    permission_code VARCHAR(128) NOT NULL,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    usable INT NOT NULL DEFAULT 1,
    operable INT NOT NULL DEFAULT 1,
    deleted INT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE (tenant_id, credential_id, permission_code)
);
COMMENT ON TABLE upm_api_credential_permission IS '系统调用接口授权';
COMMENT ON COLUMN upm_api_credential_permission.id IS '主键ID';
COMMENT ON COLUMN upm_api_credential_permission.credential_id IS '调用凭证ID';
COMMENT ON COLUMN upm_api_credential_permission.permission_code IS '接口能力编码，不依赖接口路径';
COMMENT ON COLUMN upm_api_credential_permission.tenant_id IS '所属租户，必须来自可信上下文';
COMMENT ON COLUMN upm_api_credential_permission.version IS '乐观锁版本';
COMMENT ON COLUMN upm_api_credential_permission.usable IS '是否启用，1启用0停用';
COMMENT ON COLUMN upm_api_credential_permission.operable IS '是否允许操作';
COMMENT ON COLUMN upm_api_credential_permission.deleted IS '逻辑删除，删除不释放唯一标识';
COMMENT ON COLUMN upm_api_credential_permission.create_id IS '用户创建人，系统调用为空';
COMMENT ON COLUMN upm_api_credential_permission.create_time IS '创建时间';
COMMENT ON COLUMN upm_api_credential_permission.update_time IS '修改时间，由应用更新';

CREATE TABLE IF NOT EXISTS shortlink_config (
    id BIGINT NOT NULL,
    name VARCHAR(100) NOT NULL,
    code VARCHAR(64) NOT NULL,
    target_type VARCHAR(16) NOT NULL,
    url_template VARCHAR(2048) NULL,
    default_valid_seconds BIGINT NULL,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    usable INT NOT NULL DEFAULT 1,
    operable INT NOT NULL DEFAULT 1,
    deleted INT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE (tenant_id, code)
);
COMMENT ON TABLE shortlink_config IS '短链配置';
COMMENT ON COLUMN shortlink_config.id IS '主键ID';
COMMENT ON COLUMN shortlink_config.name IS '配置名称';
COMMENT ON COLUMN shortlink_config.code IS '租户内唯一配置编码';
COMMENT ON COLUMN shortlink_config.target_type IS 'URL完整链接或TEMPLATE业务编码模板';
COMMENT ON COLUMN shortlink_config.url_template IS '模板必须包含{code}，只允许HTTP或HTTPS';
COMMENT ON COLUMN shortlink_config.default_valid_seconds IS '默认有效秒数，空表示永久';
COMMENT ON COLUMN shortlink_config.tenant_id IS '所属租户，必须来自可信上下文';
COMMENT ON COLUMN shortlink_config.version IS '乐观锁版本';
COMMENT ON COLUMN shortlink_config.usable IS '是否启用，1启用0停用';
COMMENT ON COLUMN shortlink_config.operable IS '是否允许操作';
COMMENT ON COLUMN shortlink_config.deleted IS '逻辑删除，删除不释放唯一标识';
COMMENT ON COLUMN shortlink_config.create_id IS '用户创建人，系统调用为空';
COMMENT ON COLUMN shortlink_config.create_time IS '创建时间';
COMMENT ON COLUMN shortlink_config.update_time IS '修改时间，由应用更新';

CREATE TABLE IF NOT EXISTS shortlink_domain (
    id BIGINT NOT NULL,
    host VARCHAR(253) NOT NULL,
    scheme VARCHAR(8) NOT NULL DEFAULT 'https',
    public_port INT NULL,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    usable INT NOT NULL DEFAULT 1,
    operable INT NOT NULL DEFAULT 1,
    deleted INT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE (host)
);
COMMENT ON TABLE shortlink_domain IS '短链域名';
COMMENT ON COLUMN shortlink_domain.id IS '主键ID';
COMMENT ON COLUMN shortlink_domain.host IS '全局唯一的小写域名，不含端口和路径';
COMMENT ON COLUMN shortlink_domain.scheme IS '公开链接协议，生产使用https';
COMMENT ON COLUMN shortlink_domain.public_port IS '对外端口，空表示协议默认端口';
COMMENT ON COLUMN shortlink_domain.tenant_id IS '所属租户，必须来自可信上下文';
COMMENT ON COLUMN shortlink_domain.version IS '乐观锁版本';
COMMENT ON COLUMN shortlink_domain.usable IS '是否启用，1启用0停用';
COMMENT ON COLUMN shortlink_domain.operable IS '是否允许操作';
COMMENT ON COLUMN shortlink_domain.deleted IS '逻辑删除，删除不释放唯一标识';
COMMENT ON COLUMN shortlink_domain.create_id IS '用户创建人，系统调用为空';
COMMENT ON COLUMN shortlink_domain.create_time IS '创建时间';
COMMENT ON COLUMN shortlink_domain.update_time IS '修改时间，由应用更新';

CREATE TABLE IF NOT EXISTS shortlink_namespace (
    id BIGINT NOT NULL,
    config_id BIGINT NOT NULL,
    domain_id BIGINT NOT NULL,
    path_code VARCHAR(32) NOT NULL,
    generate_type VARCHAR(16) NOT NULL,
    code_length INT NOT NULL,
    code_algorithm VARCHAR(16) NOT NULL DEFAULT 'SEQUENTIAL',
    code_key_cipher VARCHAR(128) NULL,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    usable INT NOT NULL DEFAULT 1,
    operable INT NOT NULL DEFAULT 1,
    deleted INT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE (domain_id, path_code)
);
COMMENT ON TABLE shortlink_namespace IS '短链路径配置';
COMMENT ON COLUMN shortlink_namespace.id IS '主键ID';
COMMENT ON COLUMN shortlink_namespace.config_id IS '所属短链配置ID';
COMMENT ON COLUMN shortlink_namespace.domain_id IS '所属短链域名ID';
COMMENT ON COLUMN shortlink_namespace.path_code IS '域名下的路径段，如a，不含斜杠';
COMMENT ON COLUMN shortlink_namespace.generate_type IS 'AUTO号段生成或CUSTOM调用方指定';
COMMENT ON COLUMN shortlink_namespace.code_length IS '短码长度，只支持6或8';
COMMENT ON COLUMN shortlink_namespace.code_algorithm IS '短码算法：SEQUENTIAL旧版顺序，FF1_V1打散，NONE自定义';
COMMENT ON COLUMN shortlink_namespace.code_key_cipher IS 'namespace打散密钥密文，创建后不可更改';
COMMENT ON COLUMN shortlink_namespace.tenant_id IS '所属租户，必须来自可信上下文';
COMMENT ON COLUMN shortlink_namespace.version IS '乐观锁版本';
COMMENT ON COLUMN shortlink_namespace.usable IS '是否启用，1启用0停用';
COMMENT ON COLUMN shortlink_namespace.operable IS '是否允许操作';
COMMENT ON COLUMN shortlink_namespace.deleted IS '逻辑删除，删除不释放唯一标识';
COMMENT ON COLUMN shortlink_namespace.create_id IS '用户创建人，系统调用为空';
COMMENT ON COLUMN shortlink_namespace.create_time IS '创建时间';
COMMENT ON COLUMN shortlink_namespace.update_time IS '修改时间，由应用更新';

CREATE TABLE IF NOT EXISTS shortlink_config_grant (
    id BIGINT NOT NULL,
    config_id BIGINT NOT NULL,
    credential_id BIGINT NOT NULL,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    usable INT NOT NULL DEFAULT 1,
    operable INT NOT NULL DEFAULT 1,
    deleted INT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE (tenant_id, config_id, credential_id)
);
COMMENT ON TABLE shortlink_config_grant IS '短链配置调用授权';
COMMENT ON COLUMN shortlink_config_grant.id IS '主键ID';
COMMENT ON COLUMN shortlink_config_grant.config_id IS '短链配置ID';
COMMENT ON COLUMN shortlink_config_grant.credential_id IS '同租户系统调用凭证ID';
COMMENT ON COLUMN shortlink_config_grant.tenant_id IS '所属租户，必须来自可信上下文';
COMMENT ON COLUMN shortlink_config_grant.version IS '乐观锁版本';
COMMENT ON COLUMN shortlink_config_grant.usable IS '是否启用，1启用0停用';
COMMENT ON COLUMN shortlink_config_grant.operable IS '是否允许操作';
COMMENT ON COLUMN shortlink_config_grant.deleted IS '逻辑删除，删除不释放唯一标识';
COMMENT ON COLUMN shortlink_config_grant.create_id IS '用户创建人，系统调用为空';
COMMENT ON COLUMN shortlink_config_grant.create_time IS '创建时间';
COMMENT ON COLUMN shortlink_config_grant.update_time IS '修改时间，由应用更新';

CREATE TABLE IF NOT EXISTS shortlink_link (
    id BIGINT NOT NULL,
    config_id BIGINT NOT NULL,
    namespace_id BIGINT NOT NULL,
    short_code VARCHAR(8) NOT NULL,
    target_url VARCHAR(4096) NOT NULL,
    business_code VARCHAR(512) NULL,
    batch_id VARCHAR(128) NULL,
    business_id VARCHAR(128) NULL,
    request_id VARCHAR(128) NOT NULL,
    request_hash VARCHAR(64) NOT NULL,
    expire_time TIMESTAMP(3) NULL,
    credential_id BIGINT NULL,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    usable INT NOT NULL DEFAULT 1,
    operable INT NOT NULL DEFAULT 1,
    deleted INT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    UNIQUE (namespace_id, short_code),
    UNIQUE (tenant_id, config_id, request_id)
);
COMMENT ON TABLE shortlink_link IS '短链记录';
CREATE INDEX IF NOT EXISTS idx_shortlink_link_batch ON shortlink_link (tenant_id, config_id, batch_id);
CREATE TABLE IF NOT EXISTS shortlink_batch (
    id BIGINT PRIMARY KEY,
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
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    UNIQUE (tenant_id, config_id, batch_id)
);
COMMENT ON TABLE shortlink_batch IS '短链批次幂等记录';
COMMENT ON COLUMN shortlink_link.id IS '主键ID';
COMMENT ON COLUMN shortlink_link.config_id IS '短链配置ID';
COMMENT ON COLUMN shortlink_link.namespace_id IS '路径配置ID';
COMMENT ON COLUMN shortlink_link.short_code IS '区分大小写的Base62短码';
COMMENT ON COLUMN shortlink_link.target_url IS '生成时解析的目标地址快照';
COMMENT ON COLUMN shortlink_link.business_code IS '调用方业务编码，不是配置编码';
COMMENT ON COLUMN shortlink_link.batch_id IS '批次标识，单条创建为空';
COMMENT ON COLUMN shortlink_link.business_id IS '批次内业务标识';
COMMENT ON COLUMN shortlink_link.request_id IS '配置内唯一的创建幂等标识';
COMMENT ON COLUMN shortlink_link.request_hash IS '请求参数SHA256摘要，用于检查幂等冲突';
COMMENT ON COLUMN shortlink_link.expire_time IS '短链失效时间，空表示永久';
COMMENT ON COLUMN shortlink_link.credential_id IS '系统调用创建时的凭证ID，与用户创建人分开';
COMMENT ON COLUMN shortlink_link.tenant_id IS '所属租户，必须来自可信上下文';
COMMENT ON COLUMN shortlink_link.version IS '乐观锁版本';
COMMENT ON COLUMN shortlink_link.usable IS '是否启用，1启用0停用';
COMMENT ON COLUMN shortlink_link.operable IS '是否允许操作';
COMMENT ON COLUMN shortlink_link.deleted IS '逻辑删除，删除不释放唯一标识';
COMMENT ON COLUMN shortlink_link.create_id IS '用户创建人，系统调用为空';
COMMENT ON COLUMN shortlink_link.create_time IS '创建时间';
COMMENT ON COLUMN shortlink_link.update_time IS '修改时间，由应用更新';

-- 号段不得删除或回退；namespace删除后仍保留高水位。
CREATE TABLE IF NOT EXISTS shortlink_sequence (
    namespace_id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    max_allocated_id BIGINT NOT NULL DEFAULT 0,
    step INT NOT NULL DEFAULT 1000,
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
);
COMMENT ON TABLE shortlink_sequence IS '短链号段高水位，不可回退或删除';
COMMENT ON COLUMN shortlink_sequence.namespace_id IS '路径配置ID';
COMMENT ON COLUMN shortlink_sequence.tenant_id IS '所属租户';
COMMENT ON COLUMN shortlink_sequence.max_allocated_id IS '已分配上限，包含本号';
COMMENT ON COLUMN shortlink_sequence.step IS '单次分配号段大小';
COMMENT ON COLUMN shortlink_sequence.update_time IS '最后分配时间';

-- ============================================
-- PostgreSQL 初始化脚本 (UPM 用户权限管理系统)
-- 转换说明：
--   - tenant / device 表: id 自增 (BIGSERIAL)
--   - 其他表: id 由代码雪花算法生成 (BIGINT)
--   - TINYINT → SMALLINT
--   - DATETIME(3) → TIMESTAMP(3)
--   - ON UPDATE 由触发器实现
-- ============================================

-- 部门表
CREATE TABLE upm_dept (
    id BIGINT NOT NULL,
    parent_id BIGINT,
    dept_code VARCHAR(30) NOT NULL,
    dept_name VARCHAR(30) NOT NULL,
    dept_desc VARCHAR(50) DEFAULT '',
    sort_number INT,
    dept_deep INT,
    operable SMALLINT DEFAULT 1,
    usable SMALLINT DEFAULT 1,
    deleted SMALLINT DEFAULT 0,
    tenant_id BIGINT DEFAULT 1,
    version INT DEFAULT 1,
    create_id BIGINT DEFAULT 1,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
);
CREATE INDEX idx_parent_id ON upm_dept(parent_id);
CREATE INDEX idx_dept_code ON upm_dept(dept_code);
COMMENT ON TABLE upm_dept IS '部门表';
COMMENT ON COLUMN upm_dept.id IS '主键ID';
COMMENT ON COLUMN upm_dept.parent_id IS '父id';
COMMENT ON COLUMN upm_dept.dept_code IS '部门编码';
COMMENT ON COLUMN upm_dept.dept_name IS '部门名称';
COMMENT ON COLUMN upm_dept.dept_desc IS '部门描述';
COMMENT ON COLUMN upm_dept.sort_number IS '排序';
COMMENT ON COLUMN upm_dept.dept_deep IS '深度';
COMMENT ON COLUMN upm_dept.operable IS '是否可操作 1-是 0-否';
COMMENT ON COLUMN upm_dept.usable IS '是否可用 1-启用 0-禁用';
COMMENT ON COLUMN upm_dept.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_dept.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_dept.version IS '版本号';
COMMENT ON COLUMN upm_dept.create_id IS '创建人id';
COMMENT ON COLUMN upm_dept.create_time IS '创建时间';
COMMENT ON COLUMN upm_dept.update_time IS '修改时间';

-- update_time 自动更新触发器（部门表）
CREATE OR REPLACE FUNCTION update_upm_dept_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_dept_update_time
    BEFORE UPDATE ON upm_dept
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_dept_update_time();

INSERT INTO upm_dept (id, parent_id, dept_code, dept_name, dept_desc, sort_number, dept_deep, operable, usable, deleted, tenant_id, version, create_time, update_time)
VALUES (10, 0, 'yilers', 'yilers', NULL, 1, 1, 1, 1, 0, 1, 1, '2026-01-08 15:42:17.808', '2026-01-08 15:42:17.808');


-- 职位表
CREATE TABLE upm_position (
    id BIGINT NOT NULL,
    position_code VARCHAR(30) NOT NULL,
    position_name VARCHAR(30) NOT NULL,
    position_desc VARCHAR(50),
    sort_number INT,
    operable SMALLINT DEFAULT 1,
    usable SMALLINT DEFAULT 1,
    deleted SMALLINT DEFAULT 0,
    tenant_id BIGINT DEFAULT 1,
    version INT DEFAULT 1,
    create_id BIGINT DEFAULT 1,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
);
CREATE INDEX idx_position_code ON upm_position(position_code);
COMMENT ON TABLE upm_position IS '职位表';
COMMENT ON COLUMN upm_position.id IS '主键ID';
COMMENT ON COLUMN upm_position.position_code IS '职位编码';
COMMENT ON COLUMN upm_position.position_name IS '职位名称';
COMMENT ON COLUMN upm_position.position_desc IS '职位描述';
COMMENT ON COLUMN upm_position.sort_number IS '排序';
COMMENT ON COLUMN upm_position.operable IS '是否可操作 1-是 0-否';
COMMENT ON COLUMN upm_position.usable IS '是否可用 1-启用 0-禁用';
COMMENT ON COLUMN upm_position.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_position.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_position.version IS '版本号';
COMMENT ON COLUMN upm_position.create_id IS '创建人id';
COMMENT ON COLUMN upm_position.create_time IS '创建时间';
COMMENT ON COLUMN upm_position.update_time IS '修改时间';

CREATE OR REPLACE FUNCTION update_upm_position_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_position_update_time
    BEFORE UPDATE ON upm_position
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_position_update_time();

INSERT INTO upm_position (id, position_code, position_name, position_desc, sort_number, operable, usable, deleted, tenant_id, version, create_time, update_time)
VALUES (10, 'dev', '开发', NULL, 1, 1, 1, 0, 1, 1, '2025-06-05 10:50:30.000', '2025-06-05 10:50:32.000');
INSERT INTO upm_position (id, position_code, position_name, position_desc, sort_number, operable, usable, deleted, tenant_id, version, create_time, update_time)
VALUES (20, 'user', '员工', NULL, 2, 1, 1, 0, 1, 1, '2025-06-05 11:07:01.740', '2025-06-05 11:07:01.740');


-- 用户表
CREATE TABLE upm_user (
    id BIGINT NOT NULL,
    user_type VARCHAR(20) DEFAULT 'admin',
    account VARCHAR(50) DEFAULT '',
    nickname VARCHAR(50) DEFAULT '',
    password VARCHAR(100) DEFAULT '',
    dept_id BIGINT,
    position_id BIGINT,
    name VARCHAR(50) DEFAULT '',
    gender SMALLINT,
    photo VARCHAR(255) DEFAULT '',
    id_card VARCHAR(20) DEFAULT '',
    email VARCHAR(30) DEFAULT '',
    phone VARCHAR(20) DEFAULT '',
    operable SMALLINT DEFAULT 1,
    usable SMALLINT DEFAULT 1,
    disable_type SMALLINT,
    disable_reason VARCHAR(500),
    remark VARCHAR(500),
    deleted SMALLINT DEFAULT 0,
    tenant_id BIGINT DEFAULT 1,
    version INT DEFAULT 1,
    create_id BIGINT DEFAULT 1,
    expand VARCHAR(200) DEFAULT '',
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
);
CREATE INDEX idx_dept_id ON upm_user(dept_id);
CREATE INDEX idx_account ON upm_user(account);
COMMENT ON TABLE upm_user IS '用户表';
COMMENT ON COLUMN upm_user.id IS '主键ID';
COMMENT ON COLUMN upm_user.user_type IS 'admin / user';
COMMENT ON COLUMN upm_user.account IS '账号';
COMMENT ON COLUMN upm_user.nickname IS '昵称';
COMMENT ON COLUMN upm_user.password IS '密码';
COMMENT ON COLUMN upm_user.dept_id IS '所属部门';
COMMENT ON COLUMN upm_user.position_id IS '所属职位';
COMMENT ON COLUMN upm_user.name IS '姓名';
COMMENT ON COLUMN upm_user.gender IS '性别 1-男 2-女';
COMMENT ON COLUMN upm_user.photo IS '头像';
COMMENT ON COLUMN upm_user.id_card IS '身份证编码';
COMMENT ON COLUMN upm_user.email IS '邮箱';
COMMENT ON COLUMN upm_user.phone IS '手机';
COMMENT ON COLUMN upm_user.operable IS '是否可操作 1-是 0-否';
COMMENT ON COLUMN upm_user.usable IS '是否可用 1-启用 0-禁用';
COMMENT ON COLUMN upm_user.disable_type IS '不可用原因分类 1-停用 2-离职 3-封禁';
COMMENT ON COLUMN upm_user.disable_reason IS '停用、离职或封禁原因';
COMMENT ON COLUMN upm_user.remark IS '用户管理备注';
COMMENT ON COLUMN upm_user.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_user.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_user.version IS '版本号';
COMMENT ON COLUMN upm_user.create_id IS '创建人id';
COMMENT ON COLUMN upm_user.expand IS '扩展字段';
COMMENT ON COLUMN upm_user.create_time IS '创建时间';
COMMENT ON COLUMN upm_user.update_time IS '修改时间';

CREATE OR REPLACE FUNCTION update_upm_user_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_user_update_time
    BEFORE UPDATE ON upm_user
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_user_update_time();

INSERT INTO upm_user (id, user_type, account, nickname, password, dept_id, position_id, name, gender, photo, id_card, email, phone, operable, usable, deleted, tenant_id, version, create_id, expand, create_time, update_time)
VALUES (10, 'admin', 'platform@yilers.com', '超级管理员', '$2a$10$1FylLzVNqSTschwjVyADUOcDplWdLJk2cF1N/5pd8yrep9O2RTVQa', 10, 10, '超级管理员', 1, NULL, NULL, NULL, NULL, 1, 1, 0, 1, 1, 1, '{"initPwd":true}', '2025-06-05 10:42:24.565', '2026-01-23 15:52:13.989');
INSERT INTO upm_user (id, user_type, account, nickname, password, dept_id, position_id, name, gender, photo, id_card, email, phone, operable, usable, deleted, tenant_id, version, create_id, expand, create_time, update_time)
VALUES (20, 'admin', 'admin@yilers.com', '租户管理员', '$2a$10$1FylLzVNqSTschwjVyADUOcDplWdLJk2cF1N/5pd8yrep9O2RTVQa', 10, 10, '租户管理员', 1, '', '', '', '', 1, 1, 0, 1, 23, 10, '{"initPwd":true}', '2025-06-23 17:59:34.427', '2026-01-23 15:54:59.776');


-- 角色表
CREATE TABLE upm_role (
    id BIGINT NOT NULL,
    role_code VARCHAR(50) NOT NULL,
    role_name VARCHAR(100) NOT NULL,
    role_desc VARCHAR(255),
    data_scope SMALLINT NOT NULL DEFAULT 1,
    operable SMALLINT DEFAULT 1,
    usable SMALLINT DEFAULT 1,
    deleted SMALLINT DEFAULT 0,
    tenant_id BIGINT DEFAULT 1,
    expand VARCHAR(500) DEFAULT '',
    version INT DEFAULT 1,
    create_id BIGINT DEFAULT 1,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    CONSTRAINT uk_tenant_id_role_code UNIQUE (tenant_id, role_code)
);
COMMENT ON TABLE upm_role IS '角色表';
COMMENT ON COLUMN upm_role.id IS '主键ID';
COMMENT ON COLUMN upm_role.role_code IS '角色编码';
COMMENT ON COLUMN upm_role.role_name IS '角色名称';
COMMENT ON COLUMN upm_role.role_desc IS '角色描述';
COMMENT ON COLUMN upm_role.data_scope IS '数据权限类型 1-全部 2-本部门及以下 3-本部门 4-自定义部门';
COMMENT ON COLUMN upm_role.operable IS '是否可操作 1-是 0-否';
COMMENT ON COLUMN upm_role.usable IS '是否可用 1-启用 0-禁用';
COMMENT ON COLUMN upm_role.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_role.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_role.expand IS '扩展字段';
COMMENT ON COLUMN upm_role.version IS '版本号';
COMMENT ON COLUMN upm_role.create_id IS '创建人id';
COMMENT ON COLUMN upm_role.create_time IS '创建时间';
COMMENT ON COLUMN upm_role.update_time IS '修改时间';

CREATE OR REPLACE FUNCTION update_upm_role_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_role_update_time
    BEFORE UPDATE ON upm_role
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_role_update_time();

INSERT INTO upm_role (id, role_code, role_name, role_desc, data_scope, operable, usable, deleted, tenant_id, version, create_time, update_time, expand, create_id)
VALUES (10, 'platformAdmin', '平台管理员', NULL, 1, 0, 1, 0, 1, 1, '2025-06-05 11:01:54.860', '2025-06-20 10:40:01.308', NULL, 1);
INSERT INTO upm_role (id, role_code, role_name, role_desc, data_scope, operable, usable, deleted, tenant_id, version, create_time, update_time, expand, create_id)
VALUES (20, 'tenantAdmin', '租户管理员', NULL, 2, 0, 1, 0, 1, 3, '2025-06-11 11:39:18.116', '2025-06-20 10:53:07.365', NULL, 1);
INSERT INTO upm_role (id, role_code, role_name, role_desc, data_scope, operable, usable, deleted, tenant_id, version, create_time, update_time, expand, create_id)
VALUES (30, 'deptAdmin', '部门管理员', NULL, 2, 0, 1, 0, 1, 5, '2025-06-05 11:03:13.851', '2025-06-20 13:49:48.567', NULL, 1);


-- 权限表
CREATE TABLE upm_application (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    name VARCHAR(100) NOT NULL,
    code VARCHAR(64) NOT NULL,
    icon VARCHAR(255) DEFAULT '',
    logo VARCHAR(255) DEFAULT '',
    home_url VARCHAR(500) DEFAULT '',
    sso_enabled SMALLINT NOT NULL DEFAULT 0,
    sso_secret VARCHAR(512) DEFAULT NULL,
    redirect_uris TEXT,
    sso_push_url VARCHAR(500) DEFAULT '',
    secret_update_time TIMESTAMP(3) DEFAULT NULL,
    description VARCHAR(500) DEFAULT '',
    sort_number INT NOT NULL DEFAULT 0,
    operable SMALLINT NOT NULL DEFAULT 1,
    usable SMALLINT NOT NULL DEFAULT 1,
    deleted SMALLINT NOT NULL DEFAULT 0,
    version INT NOT NULL DEFAULT 1,
    create_id BIGINT,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    CONSTRAINT uk_application_tenant_code UNIQUE (tenant_id, code, deleted)
);

CREATE TABLE upm_permission (
    app_id BIGINT NOT NULL,
    id BIGINT NOT NULL,
    source_id BIGINT DEFAULT NULL,
    parent_id BIGINT,
    menu_icon VARCHAR(50) DEFAULT '',
    component VARCHAR(50) DEFAULT '',
    cache SMALLINT DEFAULT 0,
    link SMALLINT DEFAULT 0,
    menu_url VARCHAR(255) DEFAULT '',
    sort_number INT,
    permission_code VARCHAR(50) DEFAULT '',
    permission_name VARCHAR(100) DEFAULT '',
    permission_type SMALLINT,
    operable SMALLINT DEFAULT 1,
    usable SMALLINT DEFAULT 1,
    deleted SMALLINT DEFAULT 0,
    tenant_id BIGINT DEFAULT 1,
    version INT DEFAULT 1,
    device VARCHAR(20) DEFAULT '',
    create_id BIGINT DEFAULT 1,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
);
CREATE INDEX idx_permission_parent_id ON upm_permission(parent_id);
CREATE UNIQUE INDEX uk_permission_tenant_source ON upm_permission(tenant_id, source_id);
COMMENT ON TABLE upm_permission IS '权限表';
COMMENT ON COLUMN upm_permission.id IS '主键ID';
COMMENT ON COLUMN upm_permission.source_id IS '租户1模板菜单ID';
COMMENT ON COLUMN upm_permission.parent_id IS '父id';
COMMENT ON COLUMN upm_permission.menu_icon IS 'icon';
COMMENT ON COLUMN upm_permission.component IS '组件';
COMMENT ON COLUMN upm_permission.cache IS '缓存 1-是 0-否';
COMMENT ON COLUMN upm_permission.link IS '外链 1-是 0-否';
COMMENT ON COLUMN upm_permission.menu_url IS '路由';
COMMENT ON COLUMN upm_permission.sort_number IS '排序';
COMMENT ON COLUMN upm_permission.permission_code IS '权限编码';
COMMENT ON COLUMN upm_permission.permission_name IS '权限名称';
COMMENT ON COLUMN upm_permission.permission_type IS '类型 0-目录 1-菜单 2-按钮';
COMMENT ON COLUMN upm_permission.operable IS '是否可操作 1-是 0-否';
COMMENT ON COLUMN upm_permission.usable IS '是否可用 1-启用 0-禁用';
COMMENT ON COLUMN upm_permission.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_permission.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_permission.version IS '版本号';
COMMENT ON COLUMN upm_permission.device IS '设备端';
COMMENT ON COLUMN upm_permission.create_id IS '创建人id';
COMMENT ON COLUMN upm_permission.create_time IS '创建时间';
COMMENT ON COLUMN upm_permission.update_time IS '修改时间';

CREATE OR REPLACE FUNCTION update_upm_permission_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_permission_update_time
    BEFORE UPDATE ON upm_permission
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_permission_update_time();

INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (10, 0, 'carbon:align-box-bottom-right', 'system', 1, NULL, '系统管理', 0, 0, 1, 0, 1, 1, '2025-06-05 16:15:23.519', '2025-06-10 11:51:45.730', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (110, 10, 'carbon:user-profile', 'user', 40, '', '用户管理', 1, 0, 1, 0, 1, 3, '2025-06-06 14:58:09.033', '2025-06-20 09:36:09.317', 'system/user/index', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (111, 110, NULL, NULL, 1, 'system:user:list', '列表', 2, 0, 1, 0, 1, 5, '2025-06-06 15:08:56.687', '2025-06-20 09:36:09.687', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (112, 110, NULL, NULL, 2, 'system:user:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:09.818', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (113, 110, NULL, NULL, 3, 'system:user:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:09.937', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (114, 110, NULL, NULL, 4, 'system:user:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:10.048', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (115, 110, NULL, NULL, 5, 'system:user:dataScope', '数据权限', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:10.165', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (116, 110, NULL, NULL, 6, 'system:user:updatePwd', '重置密码', 2, 0, 1, 0, 1, 1, '2025-06-12 14:37:35.951', '2025-06-20 09:36:10.165', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (117, 110, NULL, NULL, 7, 'system:user:unlock', '解除登录锁定', 2, 1, 1, 0, 1, 1, '2026-09-29 00:00:00.000', '2026-09-29 00:00:00.000', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (118, 110, NULL, NULL, 8, 'system:user:batch:add', '批量新增', 2, 1, 1, 0, 1, 1, '2026-09-30 00:00:00.000', '2026-09-30 00:00:00.000', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (120, 10, 'ic:sharp-menu', 'menu', 20, '', '菜单管理', 1, 0, 1, 0, 1, 1, '2025-06-09 13:35:10.730', '2025-06-20 09:36:10.268', 'system/menu/index', 1, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (121, 120, NULL, NULL, 1, 'system:menu:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:10.402', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (122, 120, NULL, NULL, 2, 'system:menu:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:43.538', '2025-06-20 09:36:10.535', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (123, 120, NULL, NULL, 3, 'system:menu:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:05:08.738', '2025-06-20 09:36:10.676', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (124, 120, NULL, NULL, 4, 'system:menu:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:10.787', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (130, 10, 'mingcute:department-line', 'dept', 50, '', '部门管理', 1, 0, 1, 0, 1, 1, '2025-06-09 14:44:48.238', '2025-06-20 09:36:11.132', 'system/dept/index', 1, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (131, 130, NULL, NULL, 1, 'system:dept:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.239', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (132, 130, NULL, NULL, 2, 'system:dept:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.299', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (133, 130, NULL, NULL, 3, 'system:dept:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.419', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (134, 130, NULL, NULL, 4, 'system:dept:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.584', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (196, 130, 5, 'system:dept:leader:edit', '设置主管', 2, 1, 1, 0, 1, 1, CURRENT_TIMESTAMP(3), CURRENT_TIMESTAMP(3), '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (140, 10, 'carbon:align-vertical-center', 'post', 60, '', '岗位管理', 1, 0, 1, 0, 1, 2, '2025-06-10 10:49:45.307', '2025-06-20 09:36:11.655', 'system/post/index', 1, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (141, 140, NULL, NULL, 1, 'system:position:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.746', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (142, 140, NULL, NULL, 2, 'system:position:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.830', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (143, 140, NULL, NULL, 3, 'system:position:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.908', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (144, 140, NULL, NULL, 4, 'system:position:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:11.998', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (150, 10, 'carbon:workspace', 'tenant', 10, '', '租户管理', 1, 0, 1, 0, 1, 3, '2025-06-10 15:34:04.749', '2025-06-20 09:36:12.088', 'system/tenant/index', 1, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (151, 150, NULL, NULL, 1, 'system:tenant:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.165', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (152, 150, NULL, NULL, 2, 'system:tenant:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.232', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (153, 150, NULL, NULL, 3, 'system:tenant:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.308', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (154, 150, NULL, NULL, 4, 'system:tenant:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.377', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, component, cache, link, device, create_id, app_id)
VALUES (195, 150, NULL, 5, 'system:tenant:sync', '同步应用菜单', 2, 1, 1, 0, 1, 1, '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (160, 10, 'carbon:scis-control-tower', 'role', 30, '', '角色管理', 1, 0, 1, 0, 1, 3, '2025-06-10 15:45:32.109', '2025-06-20 09:36:12.466', 'system/role/index', 1, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (161, 160, NULL, NULL, 1, 'system:role:list', '列表', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.586', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (162, 160, NULL, NULL, 2, 'system:role:add', '新增', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.650', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (163, 160, NULL, NULL, 3, 'system:role:edit', '修改', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.741', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (164, 160, NULL, NULL, 4, 'system:role:delete', '删除', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.868', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (165, 160, NULL, NULL, 5, 'system:role:bindUser', '分配用户', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.944', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (166, 160, NULL, NULL, 6, 'system:role:permission', '授权', 2, 0, 1, 0, 1, 1, '2025-06-10 11:03:04.015', '2025-06-20 09:36:12.944', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (170, 10, 'material-symbols:logo-dev-outline', 'log', 70, NULL, '日志管理', 1, 0, 1, 0, 1, 2, '2025-06-16 16:29:04.538', '2025-06-20 09:36:13.033', 'system/log/index', 1, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, create_time, update_time, component, cache, link, device, create_id, app_id)
VALUES (171, 170, NULL, NULL, 1, 'system:log:list', '列表', 2, 0, 1, 0, 1, 6, '2025-06-16 16:29:54.313', '2025-06-20 09:36:13.108', '', 0, 0, 'web', 1, 1);
INSERT INTO upm_permission (id, parent_id, menu_icon, component, cache, link, menu_url, sort_number, permission_code, permission_name, permission_type, operable, usable, deleted, tenant_id, version, device, create_id, create_time, update_time, app_id)
VALUES (180, 10, 'carbon:doc', '', 0, 1, 'http://localhost:9003/doc.html', 80, '', '接口文档', 1, 1, 1, 0, 1, 48, 'web', 10, '2025-07-02 15:47:00.771', '2026-01-23 16:05:44.405', 1);


-- 角色权限关联表
CREATE TABLE upm_role_permission (
    role_id BIGINT NOT NULL,
    permission_id BIGINT NOT NULL,
    tenant_id BIGINT DEFAULT 1,
    device VARCHAR(20) DEFAULT '',
    CONSTRAINT uk_role_permission UNIQUE (role_id, permission_id)
);
CREATE INDEX idx_role_permission_role_id ON upm_role_permission(role_id);
COMMENT ON TABLE upm_role_permission IS '角色权限关联表';
COMMENT ON COLUMN upm_role_permission.role_id IS '角色id';
COMMENT ON COLUMN upm_role_permission.permission_id IS '权限id';
COMMENT ON COLUMN upm_role_permission.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_role_permission.device IS '设备端';

INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 10, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 110, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 111, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 112, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 113, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 114, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 115, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 116, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 117, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 118, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 120, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 121, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 122, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 123, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 124, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 130, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 131, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 132, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 133, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 134, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 196, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 140, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 141, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 142, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 143, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 144, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 150, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 151, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 152, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 153, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 154, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 195, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 160, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 161, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 162, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 163, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 164, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 165, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 166, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 170, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 171, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (10, 180, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 10, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 110, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 111, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 112, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 113, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 114, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 115, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 116, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 117, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 118, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 130, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 131, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 132, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 133, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 134, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 196, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 140, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 141, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 142, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 143, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 144, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 160, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 161, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 162, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 163, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 164, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 165, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 166, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 170, 1, 'web');
INSERT INTO upm_role_permission (role_id, permission_id, tenant_id, device) VALUES (20, 171, 1, 'web');


-- 日志表
CREATE TABLE upm_log (
    id BIGINT NOT NULL,
    module VARCHAR(50),
    action VARCHAR(50),
    success SMALLINT,
    create_id BIGINT,
    create_name VARCHAR(50),
    method VARCHAR(255),
    params TEXT,
    ip VARCHAR(20),
    region VARCHAR(30),
    duration INT,
    deleted SMALLINT DEFAULT 0,
    tenant_id BIGINT DEFAULT 1,
    dept_id BIGINT,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    stack_trace TEXT,
    PRIMARY KEY (id)
);
CREATE INDEX idx_create_time ON upm_log(create_time);
COMMENT ON TABLE upm_log IS '日志表';
COMMENT ON COLUMN upm_log.id IS '主键ID';
COMMENT ON COLUMN upm_log.module IS '模块';
COMMENT ON COLUMN upm_log.action IS '动作 增删改';
COMMENT ON COLUMN upm_log.success IS '是否成功 1-是 0-否';
COMMENT ON COLUMN upm_log.create_id IS '操作人用户ID';
COMMENT ON COLUMN upm_log.create_name IS '操作人姓名快照';
COMMENT ON COLUMN upm_log.method IS '请求方法';
COMMENT ON COLUMN upm_log.params IS '请求参数';
COMMENT ON COLUMN upm_log.ip IS '请求ip';
COMMENT ON COLUMN upm_log.region IS '地区';
COMMENT ON COLUMN upm_log.duration IS '耗时 毫秒';
COMMENT ON COLUMN upm_log.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_log.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_log.dept_id IS '部门ID';
COMMENT ON COLUMN upm_log.create_time IS '创建时间';
COMMENT ON COLUMN upm_log.stack_trace IS '异常堆栈';


-- 角色部门关联表
CREATE TABLE upm_role_dept (
    role_id BIGINT NOT NULL,
    dept_id BIGINT NOT NULL,
    tenant_id BIGINT DEFAULT 1,
    CONSTRAINT uk_role_dept UNIQUE (role_id, dept_id)
);
CREATE INDEX idx_role_dept_role_id ON upm_role_dept(role_id);
COMMENT ON TABLE upm_role_dept IS '角色部门关联表';
COMMENT ON COLUMN upm_role_dept.role_id IS '角色ID';
COMMENT ON COLUMN upm_role_dept.dept_id IS '部门ID';
COMMENT ON COLUMN upm_role_dept.tenant_id IS '租户ID';


-- 用户角色关联表
CREATE TABLE upm_user_role (
    user_id BIGINT NOT NULL,
    role_id BIGINT NOT NULL,
    tenant_id BIGINT DEFAULT 1,
    CONSTRAINT uk_user_role UNIQUE (user_id, role_id)
);
CREATE INDEX idx_user_role_user_id ON upm_user_role(user_id);
CREATE INDEX idx_user_role_role_id ON upm_user_role(role_id);
COMMENT ON TABLE upm_user_role IS '用户角色关联表';
COMMENT ON COLUMN upm_user_role.user_id IS '用户ID';
COMMENT ON COLUMN upm_user_role.role_id IS '角色ID';
COMMENT ON COLUMN upm_user_role.tenant_id IS '租户ID';

INSERT INTO upm_user_role (user_id, role_id, tenant_id) VALUES (10, 10, 1);


-- 用户第三方关联表
CREATE TABLE upm_user_third (
    id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    platform VARCHAR(30) DEFAULT 'wx',
    open_id VARCHAR(128) DEFAULT NULL,
    union_id VARCHAR(128) DEFAULT NULL,
    session_key VARCHAR(100) DEFAULT '',
    expand VARCHAR(1000) DEFAULT '',
    tenant_id BIGINT DEFAULT 1,
    deleted SMALLINT DEFAULT 0,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id),
    CONSTRAINT uk_user_third_user_platform UNIQUE (tenant_id, user_id, platform),
    CONSTRAINT uk_user_third_open_platform UNIQUE (tenant_id, platform, open_id)
);
CREATE UNIQUE INDEX uk_user_third_union_platform
    ON upm_user_third (tenant_id, platform, union_id)
    WHERE union_id IS NOT NULL AND union_id <> '';
COMMENT ON TABLE upm_user_third IS '用户第三方关联表';
COMMENT ON COLUMN upm_user_third.id IS '主键ID';
COMMENT ON COLUMN upm_user_third.user_id IS '用户ID';
COMMENT ON COLUMN upm_user_third.platform IS '平台';
COMMENT ON COLUMN upm_user_third.open_id IS 'openId';
COMMENT ON COLUMN upm_user_third.union_id IS 'unionId';
COMMENT ON COLUMN upm_user_third.session_key IS 'sessionKey';
COMMENT ON COLUMN upm_user_third.expand IS '扩展字段';
COMMENT ON COLUMN upm_user_third.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_user_third.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_user_third.create_time IS '创建时间';
COMMENT ON COLUMN upm_user_third.update_time IS '修改时间';

CREATE OR REPLACE FUNCTION update_upm_user_third_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_user_third_update_time
    BEFORE UPDATE ON upm_user_third
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_user_third_update_time();


-- 第三方认证平台配置表
CREATE TABLE upm_third_auth_config (
    external_org_id VARCHAR(100),
    sync_enabled SMALLINT NOT NULL DEFAULT 0,
    sync_config TEXT,
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    platform VARCHAR(30) NOT NULL,
    client_id VARCHAR(255) DEFAULT '',
    client_secret VARCHAR(512) DEFAULT '',
    redirect_uri VARCHAR(500) DEFAULT '',
    scopes VARCHAR(1000) DEFAULT '',
    description VARCHAR(500) DEFAULT '',
    operable SMALLINT NOT NULL DEFAULT 1,
    usable SMALLINT NOT NULL DEFAULT 0,
    deleted SMALLINT NOT NULL DEFAULT 0,
    version INT NOT NULL DEFAULT 1,
    create_id BIGINT,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    CONSTRAINT uk_third_auth_tenant_platform UNIQUE (tenant_id, platform, deleted)
);
COMMENT ON TABLE upm_third_auth_config IS '第三方认证平台配置表';
COMMENT ON COLUMN upm_third_auth_config.id IS '主键ID';
COMMENT ON COLUMN upm_third_auth_config.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_third_auth_config.platform IS '第三方认证平台编码';
COMMENT ON COLUMN upm_third_auth_config.client_id IS '第三方平台Client ID或AppKey';
COMMENT ON COLUMN upm_third_auth_config.client_secret IS '第三方平台Client Secret或AppSecret';
COMMENT ON COLUMN upm_third_auth_config.redirect_uri IS '第三方平台授权回调地址';
COMMENT ON COLUMN upm_third_auth_config.scopes IS '授权范围，多个以英文逗号分隔';
COMMENT ON COLUMN upm_third_auth_config.external_org_id IS '外部企业标识';
COMMENT ON COLUMN upm_third_auth_config.sync_enabled IS '启用通讯录同步';
COMMENT ON COLUMN upm_third_auth_config.sync_config IS '最近同步选项，不含密码';
COMMENT ON COLUMN upm_third_auth_config.description IS '配置说明';
COMMENT ON COLUMN upm_third_auth_config.operable IS '是否可操作 1-是 0-否';
COMMENT ON COLUMN upm_third_auth_config.usable IS '是否启用 1-启用 0-停用';
COMMENT ON COLUMN upm_third_auth_config.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_third_auth_config.version IS '乐观锁版本号';
COMMENT ON COLUMN upm_third_auth_config.create_id IS '创建人ID';
COMMENT ON COLUMN upm_third_auth_config.create_time IS '创建时间';
COMMENT ON COLUMN upm_third_auth_config.update_time IS '更新时间';

CREATE OR REPLACE FUNCTION update_upm_third_auth_config_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_third_auth_config_update_time
    BEFORE UPDATE ON upm_third_auth_config
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_third_auth_config_update_time();


-- 租户表 (id 自增)
CREATE TABLE upm_tenant (
    id BIGINT NOT NULL,
    name VARCHAR(30) NOT NULL,
    code VARCHAR(30) NOT NULL,
    description VARCHAR(500) DEFAULT '',
    expand VARCHAR(1000) DEFAULT '',
    operable SMALLINT DEFAULT 1,
    usable SMALLINT DEFAULT 1,
    deleted SMALLINT DEFAULT 0,
    version INT DEFAULT 1,
    create_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    update_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id)
);
CREATE INDEX idx_tenant_code ON upm_tenant(code);
COMMENT ON TABLE upm_tenant IS '租户表';
COMMENT ON COLUMN upm_tenant.id IS '主键ID，自增';
COMMENT ON COLUMN upm_tenant.name IS '租户名称';
COMMENT ON COLUMN upm_tenant.code IS '租户编码';
COMMENT ON COLUMN upm_tenant.description IS '租户描述';
COMMENT ON COLUMN upm_tenant.expand IS '扩展字段';
COMMENT ON COLUMN upm_tenant.operable IS '是否可操作 1-是 0-否';
COMMENT ON COLUMN upm_tenant.usable IS '是否可用 1-启用 0-禁用';
COMMENT ON COLUMN upm_tenant.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_tenant.version IS '版本号';
COMMENT ON COLUMN upm_tenant.create_time IS '创建时间';
COMMENT ON COLUMN upm_tenant.update_time IS '更新时间';

CREATE OR REPLACE FUNCTION update_upm_tenant_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_tenant_update_time
    BEFORE UPDATE ON upm_tenant
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_tenant_update_time();

INSERT INTO upm_tenant (id, name, code, description, expand, operable, usable, deleted, version, create_time, update_time)
VALUES (1, '默认租户', 'yilers.com', '默认租户', '{"logo":"https://files.authing.co/user-contents/photos/b97119c3-5772-4a2d-804b-b9727c4cd124.png","name":"UPM"}', 0, 1, 0, 1, '2025-06-09 15:48:25', '2026-01-23 15:51:35');


-- 租户账号密码登录策略表（物理删除；无记录表示不限制）
CREATE TABLE upm_tenant_login_policy (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    max_failures INT NOT NULL DEFAULT 3,
    failure_window_minutes INT NOT NULL DEFAULT 10,
    lock_duration_minutes INT NOT NULL DEFAULT 10,
    mfa_policy VARCHAR(24) NOT NULL DEFAULT 'OPTIONAL',
    mfa_max_failures INT NOT NULL DEFAULT 5,
    mfa_lock_minutes INT NOT NULL DEFAULT 10,
    version INT NOT NULL DEFAULT 1,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    CONSTRAINT uk_tenant_login_policy_tenant UNIQUE (tenant_id)
);
COMMENT ON TABLE upm_tenant_login_policy IS '租户账号密码登录策略表';
COMMENT ON COLUMN upm_tenant_login_policy.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_tenant_login_policy.max_failures IS '统计周期内最大连续失败次数';
COMMENT ON COLUMN upm_tenant_login_policy.failure_window_minutes IS '失败统计周期，单位分钟';
COMMENT ON COLUMN upm_tenant_login_policy.lock_duration_minutes IS '账号锁定时长，单位分钟';
COMMENT ON COLUMN upm_tenant_login_policy.version IS '乐观锁版本号';

CREATE OR REPLACE FUNCTION update_upm_tenant_login_policy_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_tenant_login_policy_update_time
    BEFORE UPDATE ON upm_tenant_login_policy
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_tenant_login_policy_update_time();

INSERT INTO upm_tenant_login_policy
    (id, tenant_id, max_failures, failure_window_minutes, lock_duration_minutes, version)
VALUES (1, 1, 3, 10, 10, 1);

-- 设备表 (id 自增)
CREATE TABLE upm_device (
    id BIGINT NOT NULL,
    name VARCHAR(30) NOT NULL,
    code VARCHAR(30) NOT NULL,
    description VARCHAR(500) DEFAULT '',
    expand VARCHAR(1000) DEFAULT '',
    operable SMALLINT DEFAULT 1,
    usable SMALLINT DEFAULT 1,
    deleted SMALLINT DEFAULT 0,
    version INT DEFAULT 1,
    tenant_id BIGINT DEFAULT 1,
    create_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    update_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id)
);
CREATE INDEX idx_device_code ON upm_device(code);
COMMENT ON TABLE upm_device IS '设备表';
COMMENT ON COLUMN upm_device.id IS '主键ID，自增';
COMMENT ON COLUMN upm_device.name IS '名称';
COMMENT ON COLUMN upm_device.code IS '编码';
COMMENT ON COLUMN upm_device.description IS '描述';
COMMENT ON COLUMN upm_device.expand IS '扩展字段';
COMMENT ON COLUMN upm_device.operable IS '是否可操作 1-是 0-否';
COMMENT ON COLUMN upm_device.usable IS '是否可用 1-启用 0-禁用';
COMMENT ON COLUMN upm_device.deleted IS '是否删除 1-是 0-否';
COMMENT ON COLUMN upm_device.version IS '版本号';
COMMENT ON COLUMN upm_device.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_device.create_time IS '创建时间';
COMMENT ON COLUMN upm_device.update_time IS '更新时间';

CREATE OR REPLACE FUNCTION update_upm_device_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_device_update_time
    BEFORE UPDATE ON upm_device
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_device_update_time();

INSERT INTO upm_device (id, name, code, description, expand, operable, usable, deleted, version, tenant_id, create_time, update_time)
VALUES (10, 'web端', 'web', '', '', 0, 1, 0, 1, 1, '2025-06-11 09:13:35', '2025-06-11 09:13:35');
INSERT INTO upm_device (id, name, code, description, expand, operable, usable, deleted, version, tenant_id, create_time, update_time)
VALUES (20, 'app端', 'app', '', '', 0, 1, 0, 1, 1, '2026-01-23 15:05:36', '2026-01-23 15:05:36');


-- 用户仅自己数据权限
CREATE TABLE upm_user_data_scope (
    user_id BIGINT NOT NULL,
    interface_path VARCHAR(100) NOT NULL,
    data_scope SMALLINT DEFAULT 1,
    expand VARCHAR(500) DEFAULT '',
    tenant_id BIGINT DEFAULT 1,
    CONSTRAINT uk_user_interface UNIQUE (user_id, interface_path)
);
CREATE INDEX idx_user_data_scope_user_id ON upm_user_data_scope(user_id);
COMMENT ON TABLE upm_user_data_scope IS '用户-数据权限';
COMMENT ON COLUMN upm_user_data_scope.user_id IS '用户ID';
COMMENT ON COLUMN upm_user_data_scope.interface_path IS '接口路径';
COMMENT ON COLUMN upm_user_data_scope.data_scope IS '数据权限类型 1-全部 2-本部门及以下 3-本部门 4-自定义部门 5-仅自己';
COMMENT ON COLUMN upm_user_data_scope.expand IS '扩展字段';
COMMENT ON COLUMN upm_user_data_scope.tenant_id IS '租户ID';


-- 部门主管配置
CREATE TABLE upm_dept_leader (
    id BIGINT,
    dept_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    leader_type SMALLINT NOT NULL DEFAULT 1,
    remark VARCHAR(50) DEFAULT '',
    start_date DATE NOT NULL,
    end_date DATE DEFAULT NULL,
    tenant_id BIGINT DEFAULT 1,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (id)
);
COMMENT ON TABLE upm_dept_leader IS '部门主管配置';
COMMENT ON COLUMN upm_dept_leader.id IS '主键ID';
COMMENT ON COLUMN upm_dept_leader.dept_id IS '部门ID';
COMMENT ON COLUMN upm_dept_leader.user_id IS '主管员工ID';
COMMENT ON COLUMN upm_dept_leader.leader_type IS '主管类型 1-主管 2-副主管';
COMMENT ON COLUMN upm_dept_leader.remark IS '备注';
COMMENT ON COLUMN upm_dept_leader.start_date IS '任职开始日期';
COMMENT ON COLUMN upm_dept_leader.end_date IS '任职结束日期（不包含当天）, NULL表示仍在任';
COMMENT ON COLUMN upm_dept_leader.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_dept_leader.create_time IS '创建时间';
COMMENT ON COLUMN upm_dept_leader.update_time IS '更新时间';
CREATE INDEX idx_dept_leader_dept ON upm_dept_leader (tenant_id, dept_id, end_date);
CREATE INDEX idx_dept_leader_user ON upm_dept_leader (tenant_id, user_id, end_date);

CREATE OR REPLACE FUNCTION update_upm_dept_leader_update_time()
RETURNS TRIGGER AS $$
BEGIN
    NEW.update_time = CURRENT_TIMESTAMP(3);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_upm_dept_leader_update_time
    BEFORE UPDATE ON upm_dept_leader
    FOR EACH ROW
    EXECUTE FUNCTION update_upm_dept_leader_update_time();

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

-- Warm-Flow v1.8.9 原生流程表；来源：Dromara/warm-flow v1.8.9 官方 PostgreSQL 全量脚本。
-- 仅创建引擎七张 flow_ 表；项目自有扩展表使用 flow_ext_ 前缀。
CREATE TABLE flow_definition
(
    id              int8         NOT NULL,
    flow_code       varchar(40)  NOT NULL,
    flow_name       varchar(100) NOT NULL,
    model_value     varchar(40)  NOT NULL DEFAULT 'CLASSICS',
    category        varchar(100) NULL,
    "version"       varchar(20)  NOT NULL,
    is_publish      int2         NOT NULL DEFAULT 0,
    form_custom     bpchar(1)    NULL     DEFAULT 'N':: character varying,
    form_path       varchar(100) NULL,
    activity_status int2         NOT NULL DEFAULT 1,
    listener_type   varchar(100) NULL,
    listener_path   varchar(400) NULL,
    ext             varchar(500) NULL,
    create_time     timestamp    NULL,
    create_by       varchar(64)  NULL     DEFAULT '':: character varying,
    update_time     timestamp    NULL,
    update_by       varchar(64)  NULL     DEFAULT '':: character varying,
    del_flag        bpchar(1)    NULL     DEFAULT '0':: character varying,
    tenant_id       varchar(40)  NULL,
    CONSTRAINT flow_definition_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE flow_definition IS '流程定义表';

COMMENT ON COLUMN flow_definition.id IS '主键id';
COMMENT ON COLUMN flow_definition.flow_code IS '流程编码';
COMMENT ON COLUMN flow_definition.flow_name IS '流程名称';
COMMENT ON COLUMN flow_definition.model_value IS '设计器模型（CLASSICS经典模型 MIMIC仿钉钉模型）';
COMMENT ON COLUMN flow_definition.category IS '流程类别';
COMMENT ON COLUMN flow_definition."version" IS '流程版本';
COMMENT ON COLUMN flow_definition.is_publish IS '是否发布（0未发布 1已发布 9失效）';
COMMENT ON COLUMN flow_definition.form_custom IS '审批表单是否自定义（Y是 N否）';
COMMENT ON COLUMN flow_definition.form_path IS '审批表单路径';
COMMENT ON COLUMN flow_definition.activity_status IS '流程激活状态（0挂起 1激活）';
COMMENT ON COLUMN flow_definition.listener_type IS '监听器类型';
COMMENT ON COLUMN flow_definition.listener_path IS '监听器路径';
COMMENT ON COLUMN flow_definition.ext IS '扩展字段，预留给业务系统使用';
COMMENT ON COLUMN flow_definition.create_time IS '创建时间';
COMMENT ON COLUMN flow_definition.create_by IS '创建人';
COMMENT ON COLUMN flow_definition.update_time IS '更新时间';
COMMENT ON COLUMN flow_definition.update_by IS '更新人';
COMMENT ON COLUMN flow_definition.del_flag IS '删除标志';
COMMENT ON COLUMN flow_definition.tenant_id IS '租户id';

CREATE TABLE flow_node
(
    id              int8          NOT NULL,
    node_type       int2          NOT NULL,
    definition_id   int8          NOT NULL,
    node_code       varchar(100)  NOT NULL,
    node_name       varchar(100)  NULL,
    permission_flag varchar(200)  NULL,
    node_ratio      varchar(200) NULL,
    coordinate      varchar(100)  NULL,
    any_node_skip   varchar(100)  NULL,
    listener_type   varchar(100)  NULL,
    listener_path   varchar(400)  NULL,
    form_custom     bpchar(1)     NULL DEFAULT 'N':: character varying,
    form_path       varchar(100)  NULL,
    "version"       varchar(20)   NOT NULL,
    create_time     timestamp     NULL,
    create_by       varchar(64)   NULL     DEFAULT '':: character varying,
    update_time     timestamp     NULL,
    update_by       varchar(64)   NULL     DEFAULT '':: character varying,
    ext             text          NULL,
    del_flag        bpchar(1)     NULL DEFAULT '0':: character varying,
    tenant_id       varchar(40)   NULL,
    CONSTRAINT flow_node_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE flow_node IS '流程节点表';

COMMENT ON COLUMN flow_node.id IS '主键id';
COMMENT ON COLUMN flow_node.node_type IS '节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）';
COMMENT ON COLUMN flow_node.definition_id IS '流程定义id';
COMMENT ON COLUMN flow_node.node_code IS '流程节点编码';
COMMENT ON COLUMN flow_node.node_name IS '流程节点名称';
COMMENT ON COLUMN flow_node.permission_flag IS '权限标识（权限类型:权限标识，可以多个，用@@隔开)';
COMMENT ON COLUMN flow_node.node_ratio IS '流程签署比例值';
COMMENT ON COLUMN flow_node.coordinate IS '坐标';
COMMENT ON COLUMN flow_node.any_node_skip IS '任意结点跳转';
COMMENT ON COLUMN flow_node.listener_type IS '监听器类型';
COMMENT ON COLUMN flow_node.listener_path IS '监听器路径';
COMMENT ON COLUMN flow_node.form_custom IS '审批表单是否自定义（Y是 N否）';
COMMENT ON COLUMN flow_node.form_path IS '审批表单路径';
COMMENT ON COLUMN flow_node."version" IS '版本';
COMMENT ON COLUMN flow_node.create_time IS '创建时间';
COMMENT ON COLUMN flow_node.create_by IS '创建人';
COMMENT ON COLUMN flow_node.update_time IS '更新时间';
COMMENT ON COLUMN flow_node.update_by IS '更新人';
COMMENT ON COLUMN flow_node.ext IS '节点扩展属性';
COMMENT ON COLUMN flow_node.del_flag IS '删除标志';
COMMENT ON COLUMN flow_node.tenant_id IS '租户id';


CREATE TABLE flow_skip
(
    id             int8         NOT NULL,
    definition_id  int8         NOT NULL,
    now_node_code  varchar(100) NOT NULL,
    now_node_type  int2         NULL,
    next_node_code varchar(100) NOT NULL,
    next_node_type int2         NULL,
    skip_name      varchar(100) NULL,
    skip_type      varchar(40)  NULL,
    skip_condition varchar(200) NULL,
    coordinate     varchar(100) NULL,
    create_time    timestamp    NULL,
    create_by      varchar(64)  NULL     DEFAULT '':: character varying,
    update_time    timestamp    NULL,
    update_by      varchar(64)  NULL     DEFAULT '':: character varying,
    del_flag       bpchar(1)    NULL DEFAULT '0':: character varying,
    tenant_id      varchar(40)  NULL,
    CONSTRAINT flow_skip_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE flow_skip IS '节点跳转关联表';

COMMENT ON COLUMN flow_skip.id IS '主键id';
COMMENT ON COLUMN flow_skip.definition_id IS '流程定义id';
COMMENT ON COLUMN flow_skip.now_node_code IS '当前流程节点的编码';
COMMENT ON COLUMN flow_skip.now_node_type IS '当前节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）';
COMMENT ON COLUMN flow_skip.next_node_code IS '下一个流程节点的编码';
COMMENT ON COLUMN flow_skip.next_node_type IS '下一个节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）';
COMMENT ON COLUMN flow_skip.skip_name IS '跳转名称';
COMMENT ON COLUMN flow_skip.skip_type IS '跳转类型（PASS审批通过 REJECT退回）';
COMMENT ON COLUMN flow_skip.skip_condition IS '跳转条件';
COMMENT ON COLUMN flow_skip.coordinate IS '坐标';
COMMENT ON COLUMN flow_skip.create_time IS '创建时间';
COMMENT ON COLUMN flow_skip.create_by IS '创建人';
COMMENT ON COLUMN flow_skip.update_time IS '更新时间';
COMMENT ON COLUMN flow_skip.update_by IS '更新人';
COMMENT ON COLUMN flow_skip.del_flag IS '删除标志';
COMMENT ON COLUMN flow_skip.tenant_id IS '租户id';

CREATE TABLE flow_instance
(
    id              int8         NOT NULL,
    definition_id   int8         NOT NULL,
    business_id     varchar(40)  NOT NULL,
    node_type       int2         NOT NULL,
    node_code       varchar(40)  NOT NULL,
    node_name       varchar(100) NULL,
    variable        text         NULL,
    flow_status     varchar(20)  NOT NULL,
    activity_status int2         NOT NULL DEFAULT 1,
    def_json        text         NULL,
    create_time     timestamp    NULL,
    create_by       varchar(64)  NULL     DEFAULT '':: character varying,
    update_time     timestamp    NULL,
    update_by       varchar(64)  NULL     DEFAULT '':: character varying,
    ext             varchar(500) NULL,
    del_flag        bpchar(1)    NULL     DEFAULT '0':: character varying,
    tenant_id       varchar(40)  NULL,
    CONSTRAINT flow_instance_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE flow_instance IS '流程实例表';

COMMENT ON COLUMN flow_instance.id IS '主键id';
COMMENT ON COLUMN flow_instance.definition_id IS '对应flow_definition表的id';
COMMENT ON COLUMN flow_instance.business_id IS '业务id';
COMMENT ON COLUMN flow_instance.node_type IS '节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）';
COMMENT ON COLUMN flow_instance.node_code IS '流程节点编码';
COMMENT ON COLUMN flow_instance.node_name IS '流程节点名称';
COMMENT ON COLUMN flow_instance.variable IS '任务变量';
COMMENT ON COLUMN flow_instance.flow_status IS '流程状态（0待提交 1审批中 2审批通过 4终止 5作废 6撤销 8已完成 9已退回 10失效 11拿回）';
COMMENT ON COLUMN flow_instance.activity_status IS '流程激活状态（0挂起 1激活）';
COMMENT ON COLUMN flow_instance.def_json IS '流程定义json';
COMMENT ON COLUMN flow_instance.create_time IS '创建时间';
COMMENT ON COLUMN flow_instance.create_by IS '创建人';
COMMENT ON COLUMN flow_instance.update_time IS '更新时间';
COMMENT ON COLUMN flow_instance.update_by IS '更新人';
COMMENT ON COLUMN flow_instance.ext IS '扩展字段，预留给业务系统使用';
COMMENT ON COLUMN flow_instance.del_flag IS '删除标志';
COMMENT ON COLUMN flow_instance.tenant_id IS '租户id';

CREATE TABLE flow_task
(
    id            int8         NOT NULL,
    definition_id int8         NOT NULL,
    instance_id   int8         NOT NULL,
    node_code     varchar(100) NOT NULL,
    node_name     varchar(100) NULL,
    node_type     int2         NOT NULL,
    flow_status      varchar(20)  NOT NULL,
    form_custom   bpchar(1)    NULL DEFAULT 'N':: character varying,
    form_path     varchar(100) NULL,
    create_time   timestamp    NULL,
    create_by     varchar(64)  NULL     DEFAULT '':: character varying,
    update_time   timestamp    NULL,
    update_by     varchar(64)  NULL     DEFAULT '':: character varying,
    del_flag      bpchar(1)    NULL DEFAULT '0':: character varying,
    tenant_id     varchar(40)  NULL,
    CONSTRAINT flow_task_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE flow_task IS '待办任务表';

COMMENT ON COLUMN flow_task.id IS '主键id';
COMMENT ON COLUMN flow_task.definition_id IS '对应flow_definition表的id';
COMMENT ON COLUMN flow_task.instance_id IS '对应flow_instance表的id';
COMMENT ON COLUMN flow_task.node_code IS '节点编码';
COMMENT ON COLUMN flow_task.node_name IS '节点名称';
COMMENT ON COLUMN flow_task.node_type IS '节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）';
COMMENT ON COLUMN flow_task.flow_status IS '流程状态（0待提交 1审批中 2审批通过 4终止 5作废 6撤销 8已完成 9已退回 10失效 11拿回）';
COMMENT ON COLUMN flow_task.form_custom IS '审批表单是否自定义（Y是 N否）';
COMMENT ON COLUMN flow_task.form_path IS '审批表单路径';
COMMENT ON COLUMN flow_task.create_time IS '创建时间';
COMMENT ON COLUMN flow_task.create_by IS '创建人';
COMMENT ON COLUMN flow_task.update_time IS '更新时间';
COMMENT ON COLUMN flow_task.update_by IS '更新人';
COMMENT ON COLUMN flow_task.del_flag IS '删除标志';
COMMENT ON COLUMN flow_task.tenant_id IS '租户id';

CREATE TABLE flow_his_task
(
    id               int8         NOT NULL,
    definition_id    int8         NOT NULL,
    instance_id      int8         NOT NULL,
    task_id          int8         NOT NULL,
    node_code        varchar(100) NULL,
    node_name        varchar(100) NULL,
    node_type        int2         NULL,
    target_node_code varchar(200) NULL,
    target_node_name varchar(200) NULL,
    approver         varchar(40)  NULL,
    cooperate_type   int2         NOT NULL DEFAULT 0,
    collaborator     varchar(500)  NULL,
    skip_type        varchar(10)  NULL,
    flow_status      varchar(20)  NOT NULL,
    form_custom      bpchar(1)    NULL     DEFAULT 'N':: character varying,
    form_path        varchar(100) NULL,
    ext              text         NULL,
    message          varchar(500) NULL,
    variable         text         NULL,
    create_time      timestamp    NULL,
    update_time      timestamp    NULL,
    del_flag         bpchar(1)    NULL     DEFAULT '0':: character varying,
    tenant_id        varchar(40)  NULL,
    CONSTRAINT flow_his_task_pkey PRIMARY KEY (id)
);
COMMENT ON TABLE flow_his_task IS '历史任务记录表';

COMMENT ON COLUMN flow_his_task.id IS '主键id';
COMMENT ON COLUMN flow_his_task.definition_id IS '对应flow_definition表的id';
COMMENT ON COLUMN flow_his_task.instance_id IS '对应flow_instance表的id';
COMMENT ON COLUMN flow_his_task.task_id IS '对应flow_task表的id';
COMMENT ON COLUMN flow_his_task.node_code IS '开始节点编码';
COMMENT ON COLUMN flow_his_task.node_name IS '开始节点名称';
COMMENT ON COLUMN flow_his_task.node_type IS '开始节点类型（0开始节点 1中间节点 2结束节点 3互斥网关 4并行网关）';
COMMENT ON COLUMN flow_his_task.target_node_code IS '目标节点编码';
COMMENT ON COLUMN flow_his_task.target_node_name IS '结束节点名称';
COMMENT ON COLUMN flow_his_task.approver IS '审批者';
COMMENT ON COLUMN flow_his_task.cooperate_type IS '协作方式(1审批 2转办 3委派 4会签 5票签 6加签 7减签)';
COMMENT ON COLUMN flow_his_task.collaborator IS '协作人';
COMMENT ON COLUMN flow_his_task.skip_type IS '流转类型（PASS通过 REJECT退回 NONE无动作）';
COMMENT ON COLUMN flow_his_task.flow_status IS '流程状态（0待提交 1审批中 2审批通过 4终止 5作废 6撤销 8已完成 9已退回 10失效 11拿回）';
COMMENT ON COLUMN flow_his_task.form_custom IS '审批表单是否自定义（Y是 N否）';
COMMENT ON COLUMN flow_his_task.form_path IS '审批表单路径';
COMMENT ON COLUMN flow_his_task.message IS '审批意见';
COMMENT ON COLUMN flow_his_task.variable IS '任务变量';
COMMENT ON COLUMN flow_his_task.ext IS '扩展字段，预留给业务系统使用';
COMMENT ON COLUMN flow_his_task.create_time IS '任务开始时间';
COMMENT ON COLUMN flow_his_task.update_time IS '审批完成时间';
COMMENT ON COLUMN flow_his_task.del_flag IS '删除标志';
COMMENT ON COLUMN flow_his_task.tenant_id IS '租户id';

CREATE TABLE flow_user
(
    id           int8        NOT NULL,
    "type"       bpchar(1)   NOT NULL,
    processed_by varchar(80) NULL,
    associated   int8        NOT NULL,
    create_time  timestamp    NULL,
    create_by    varchar(64)  NULL     DEFAULT '':: character varying,
    update_time  timestamp    NULL,
    update_by    varchar(64)  NULL     DEFAULT '':: character varying,
    del_flag     bpchar(1)   NULL DEFAULT '0':: character varying,
    tenant_id    varchar(40) NULL,
    CONSTRAINT flow_user_pk PRIMARY KEY (id)
);
CREATE INDEX user_processed_type ON flow_user USING btree (processed_by, type);
CREATE INDEX user_associated_idx ON FLOW_USER USING btree (associated);
COMMENT ON TABLE flow_user IS '流程用户表';

COMMENT ON COLUMN flow_user.id IS '主键id';
COMMENT ON COLUMN flow_user."type" IS '人员类型（1待办任务的审批人权限 2待办任务的转办人权限 3待办任务的委托人权限）';
COMMENT ON COLUMN flow_user.processed_by IS '权限人';
COMMENT ON COLUMN flow_user.associated IS '任务表id';
COMMENT ON COLUMN flow_user.create_time IS '创建时间';
COMMENT ON COLUMN flow_user.create_by IS '创建人';
COMMENT ON COLUMN flow_user.update_time IS '更新时间';
COMMENT ON COLUMN flow_user.update_by IS '更新人';
COMMENT ON COLUMN flow_user.del_flag IS '删除标志';
COMMENT ON COLUMN flow_user.tenant_id IS '租户id';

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
-- 请假示例业务表；状态实时关联引擎实例，不重复存储。
CREATE TABLE flow_ext_leave (
    id BIGINT PRIMARY KEY,
    tenant_id VARCHAR(40) NOT NULL,
    applicant_id VARCHAR(64) NOT NULL,
    applicant_name VARCHAR(100) NOT NULL,
    leave_type VARCHAR(20) NOT NULL,
    start_time TIMESTAMP NOT NULL,
    end_time TIMESTAMP NOT NULL,
    duration_hours NUMERIC(8,1) NOT NULL,
    reason VARCHAR(1000) NOT NULL,
    flow_code VARCHAR(40) NOT NULL,
    instance_id BIGINT,
    version INTEGER NOT NULL DEFAULT 1,
    create_time TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    update_time TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_flow_leave_instance UNIQUE (tenant_id, instance_id)
);
CREATE INDEX idx_flow_leave_mine ON flow_ext_leave(tenant_id, applicant_id, create_time, id);
COMMENT ON TABLE flow_ext_leave IS '请假申请业务表';
COMMENT ON COLUMN flow_ext_leave.id IS '请假申请ID';
COMMENT ON COLUMN flow_ext_leave.tenant_id IS '租户ID，与Flow引擎保持字符串类型';
COMMENT ON COLUMN flow_ext_leave.applicant_id IS '申请人用户ID';
COMMENT ON COLUMN flow_ext_leave.applicant_name IS '申请人姓名快照';
COMMENT ON COLUMN flow_ext_leave.leave_type IS 'PERSONAL事假 SICK病假 ANNUAL年假 COMP_TIME调休 OTHER其他';
COMMENT ON COLUMN flow_ext_leave.start_time IS '请假开始时间';
COMMENT ON COLUMN flow_ext_leave.end_time IS '请假结束时间';
COMMENT ON COLUMN flow_ext_leave.duration_hours IS '请假小时数，0.5的整数倍，不自动计算排班';
COMMENT ON COLUMN flow_ext_leave.reason IS '请假原因，不放入流程变量';
COMMENT ON COLUMN flow_ext_leave.flow_code IS '绑定流程编码，默认由服务端配置为leave';
COMMENT ON COLUMN flow_ext_leave.instance_id IS '流程实例ID，空值表示草稿';
COMMENT ON COLUMN flow_ext_leave.version IS '乐观锁版本';
COMMENT ON COLUMN flow_ext_leave.create_time IS '创建时间';
COMMENT ON COLUMN flow_ext_leave.update_time IS '最后编辑或提交时间';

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

-- 自动抄送：新库全量初始化。后续升级的已有库执行20261020_flow_cc.postgres.sql。
CREATE TABLE flow_cc (
    id BIGINT PRIMARY KEY,
    tenant_id VARCHAR(40) NOT NULL,
    instance_id BIGINT NOT NULL,
    source_task_id BIGINT NOT NULL,
    node_code VARCHAR(100) NOT NULL,
    node_name VARCHAR(200) NOT NULL,
    recipient_id VARCHAR(40) NOT NULL,
    recipient_name VARCHAR(128) NOT NULL,
    create_time TIMESTAMP(3) NOT NULL,
    read_time TIMESTAMP(3),
    CONSTRAINT uk_flow_cc_task_recipient UNIQUE (tenant_id,source_task_id,recipient_id)
);
COMMENT ON TABLE flow_cc IS '流程节点自动抄送接收记录';
CREATE INDEX idx_flow_cc_inbox ON flow_cc(tenant_id,recipient_id,create_time,id);
CREATE INDEX idx_flow_cc_instance ON flow_cc(tenant_id,instance_id);
CREATE TEMPORARY TABLE migration_flow_cc_ids AS
SELECT p.id AS parent_id,p.app_id,(SELECT COALESCE(MAX(id),0) FROM upm_permission) AS base_id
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

-- 申请人拿回和撤销按钮；已有数据库升级执行20261021_flow_instance_actions.postgres.sql。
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
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    resource_code VARCHAR(80) NOT NULL,
    resource_name VARCHAR(100) NOT NULL,
    field_code VARCHAR(80) NOT NULL,
    field_name VARCHAR(100) NOT NULL,
    sort_number INT NOT NULL DEFAULT 0,
    version INT NOT NULL DEFAULT 1,
    usable SMALLINT NOT NULL DEFAULT 1,
    operable SMALLINT NOT NULL DEFAULT 0,
    deleted SMALLINT NOT NULL DEFAULT 0,
    create_id BIGINT,
    create_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP(3)
);
CREATE INDEX IF NOT EXISTS idx_field_resource ON upm_field (tenant_id, resource_code, field_code);
CREATE TABLE IF NOT EXISTS upm_role_field (
    tenant_id BIGINT NOT NULL,
    role_id BIGINT NOT NULL,
    field_id BIGINT NOT NULL,
    view_mode VARCHAR(20) NOT NULL,
    mask_mode VARCHAR(20),
    mask_start INT,
    mask_end INT,
    mask_count INT,
    CONSTRAINT uk_role_field UNIQUE (tenant_id, role_id, field_id)
);
INSERT INTO upm_field (id,tenant_id,resource_code,resource_name,field_code,field_name)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_field)+ROW_NUMBER() OVER (ORDER BY t.id,d.code),
t.id,'system:user','用户资料',d.code,d.label
FROM upm_tenant t CROSS JOIN (SELECT 'phone' AS code, '手机号' AS label UNION ALL SELECT 'email', '邮箱') d
WHERE t.deleted=0
AND NOT EXISTS (SELECT 1 FROM upm_field f WHERE f.tenant_id=t.id
AND f.resource_code='system:user' AND f.field_code=d.code AND f.deleted=0);
INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY p.id),
p.id,p.app_id,p.tenant_id,'字段权限',2,'system:role:field',8,p.device,1,1,0,1
FROM upm_permission p WHERE p.component='system/role/index' AND p.deleted=0
AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.parent_id=p.id AND x.tenant_id=p.tenant_id
AND x.app_id=p.app_id AND x.permission_code='system:role:field' AND x.deleted=0);
INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,p.device FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
WHERE r.role_code IN ('platformAdmin','tenantAdmin') AND r.deleted=0
AND p.permission_code='system:role:field' AND p.deleted=0
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id);
DROP TABLE IF EXISTS upm_role_column;
-- 核验：目录包含本租户system:user的phone/email；角色管理有system:role:field按钮。重新登录后授权其他角色。

COMMENT ON TABLE upm_field IS '业务字段权限目录';
COMMENT ON COLUMN upm_field.id IS '字段目录ID';
COMMENT ON COLUMN upm_field.tenant_id IS '所属租户ID';
COMMENT ON COLUMN upm_field.resource_code IS '业务资源编码';
COMMENT ON COLUMN upm_field.resource_name IS '业务资源名称';
COMMENT ON COLUMN upm_field.field_code IS '业务字段编码';
COMMENT ON COLUMN upm_field.field_name IS '字段显示名称';
COMMENT ON COLUMN upm_field.sort_number IS '排序';

COMMENT ON TABLE upm_role_field IS '角色字段授权';
COMMENT ON COLUMN upm_role_field.tenant_id IS '所属租户ID';
COMMENT ON COLUMN upm_role_field.role_id IS '角色ID';
COMMENT ON COLUMN upm_role_field.field_id IS '字段目录ID';
COMMENT ON COLUMN upm_role_field.view_mode IS '限制方式 MASKED/HIDDEN，无记录表示完整可见';
COMMENT ON COLUMN upm_role_field.mask_mode IS '遮盖方式 MIDDLE/FROM_START/FROM_END';
COMMENT ON COLUMN upm_role_field.mask_start IS '遮盖起始位';
COMMENT ON COLUMN upm_role_field.mask_end IS '遮盖结束位';
COMMENT ON COLUMN upm_role_field.mask_count IS '中间遮盖位数';


-- Notice 站内消息与邮件。执行前备份并停止写入；MySQL 5.7+/PostgreSQL。

-- IF NOT EXISTS支持完整执行后的重跑；已有同名表时需核验结构，不能用于修复部分字段差异。

-- 执行期间不要并发创建菜单；新菜单使用现有最大ID后的连续区间。

CREATE TABLE IF NOT EXISTS notice_message (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    deleted SMALLINT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    title VARCHAR(200) NULL,
    content TEXT NULL,
    content_type VARCHAR(20) NULL,
    message_type VARCHAR(30) NULL,
    business_type VARCHAR(100) NULL,
    business_id VARCHAR(128) NULL,
    request_id VARCHAR(128) NULL,
    target_config TEXT NULL,
    recipient_snapshot TEXT NULL,
    action_url VARCHAR(1000) NULL,
    publish_status VARCHAR(30) NULL,
    scheduled_time TIMESTAMP(3) NULL,
    publish_time TIMESTAMP(3) NULL,
    recipient_count BIGINT NOT NULL DEFAULT 0,
    failure_reason TEXT NULL,
    lease_token VARCHAR(64) NULL,
    lease_until TIMESTAMP(3) NULL,
    request_hash VARCHAR(64) NULL
);

COMMENT ON TABLE notice_message IS '站内消息';

COMMENT ON COLUMN notice_message.id IS '主键ID';

COMMENT ON COLUMN notice_message.tenant_id IS '所属租户';

COMMENT ON COLUMN notice_message.version IS '乐观锁版本';

COMMENT ON COLUMN notice_message.deleted IS '逻辑删除';

COMMENT ON COLUMN notice_message.create_id IS '创建用户';

COMMENT ON COLUMN notice_message.create_time IS '创建时间';

COMMENT ON COLUMN notice_message.update_time IS '更新时间';

COMMENT ON COLUMN notice_message.title IS '标题';

COMMENT ON COLUMN notice_message.content IS '正文';

COMMENT ON COLUMN notice_message.content_type IS 'TEXT、HTML、MARKDOWN';

COMMENT ON COLUMN notice_message.message_type IS 'ANNOUNCEMENT、APPROVAL、BUSINESS';

COMMENT ON COLUMN notice_message.business_type IS '来源业务类型';

COMMENT ON COLUMN notice_message.business_id IS '来源业务ID或批次号';

COMMENT ON COLUMN notice_message.request_id IS '可选幂等请求号';

COMMENT ON COLUMN notice_message.target_config IS '接收范围JSON';

COMMENT ON COLUMN notice_message.recipient_snapshot IS '发布时冻结的接收人快照，不向列表输出';

COMMENT ON COLUMN notice_message.action_url IS '站内相对跳转路径';

COMMENT ON COLUMN notice_message.publish_status IS '发布状态';

COMMENT ON COLUMN notice_message.scheduled_time IS '计划发布时间';

COMMENT ON COLUMN notice_message.publish_time IS '发布完成时间';

COMMENT ON COLUMN notice_message.recipient_count IS '已生成接收记录数';

COMMENT ON COLUMN notice_message.failure_reason IS '发布失败原因';

COMMENT ON COLUMN notice_message.lease_token IS '任务处理租约标识';

COMMENT ON COLUMN notice_message.lease_until IS '任务租约到期时间';

COMMENT ON COLUMN notice_message.request_hash IS '幂等请求内容摘要';

CREATE UNIQUE INDEX IF NOT EXISTS uk_notice_message_request ON notice_message (tenant_id, request_id);

CREATE INDEX IF NOT EXISTS idx_notice_message_task ON notice_message (publish_status, lease_until, scheduled_time);

CREATE INDEX IF NOT EXISTS idx_notice_message_business ON notice_message (tenant_id, business_type, business_id);

CREATE TABLE IF NOT EXISTS notice_mail_config (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    deleted SMALLINT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    name VARCHAR(100) NULL,
    code VARCHAR(100) NOT NULL,
    smtp_host VARCHAR(255) NULL,
    smtp_port INT NULL,
    security_mode VARCHAR(20) NULL,
    username VARCHAR(255) NULL,
    password_cipher TEXT NULL,
    from_address VARCHAR(255) NULL,
    from_name VARCHAR(100) NULL,
    reply_to VARCHAR(255) NULL,
    usable SMALLINT NOT NULL DEFAULT 1,
    description VARCHAR(500) NULL
);

COMMENT ON TABLE notice_mail_config IS '租户SMTP发件配置';

COMMENT ON COLUMN notice_mail_config.id IS '主键ID';

COMMENT ON COLUMN notice_mail_config.tenant_id IS '所属租户';

COMMENT ON COLUMN notice_mail_config.version IS '乐观锁版本';

COMMENT ON COLUMN notice_mail_config.deleted IS '逻辑删除';

COMMENT ON COLUMN notice_mail_config.create_id IS '创建用户';

COMMENT ON COLUMN notice_mail_config.create_time IS '创建时间';

COMMENT ON COLUMN notice_mail_config.update_time IS '更新时间';

COMMENT ON COLUMN notice_mail_config.name IS '配置名称';

COMMENT ON COLUMN notice_mail_config.code IS '租户内有效配置编码';

COMMENT ON COLUMN notice_mail_config.smtp_host IS 'SMTP地址';

COMMENT ON COLUMN notice_mail_config.smtp_port IS 'SMTP端口';

COMMENT ON COLUMN notice_mail_config.security_mode IS 'NONE、TLS、STARTTLS';

COMMENT ON COLUMN notice_mail_config.username IS 'SMTP用户名';

COMMENT ON COLUMN notice_mail_config.password_cipher IS 'SMTP授权码密文，禁止回显';

COMMENT ON COLUMN notice_mail_config.from_address IS '发件邮箱';

COMMENT ON COLUMN notice_mail_config.from_name IS '发件显示名称';

COMMENT ON COLUMN notice_mail_config.reply_to IS '回复邮箱';

COMMENT ON COLUMN notice_mail_config.usable IS '是否启用';

COMMENT ON COLUMN notice_mail_config.description IS '说明';

CREATE UNIQUE INDEX IF NOT EXISTS uk_notice_mail_config_code ON notice_mail_config (tenant_id,code) WHERE deleted=0;

CREATE TABLE IF NOT EXISTS notice_mail_config_grant (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    config_id BIGINT NOT NULL,
    credential_id BIGINT NOT NULL,
    CONSTRAINT uk_notice_mail_config_grant UNIQUE (tenant_id,config_id,credential_id)
);

COMMENT ON TABLE notice_mail_config_grant IS 'SMTP发件配置调用授权';
COMMENT ON COLUMN notice_mail_config_grant.tenant_id IS '所属租户';
COMMENT ON COLUMN notice_mail_config_grant.config_id IS 'SMTP发件配置ID';
COMMENT ON COLUMN notice_mail_config_grant.credential_id IS '系统调用凭证ID';

CREATE TABLE IF NOT EXISTS notice_mail_template (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    deleted SMALLINT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    name VARCHAR(100) NULL,
    code VARCHAR(100) NOT NULL,
    subject VARCHAR(500) NULL,
    content_type VARCHAR(20) NULL,
    content TEXT NULL,
    variable_config TEXT NULL,
    usable SMALLINT NOT NULL DEFAULT 1,
    description VARCHAR(500) NULL
);

COMMENT ON TABLE notice_mail_template IS '租户邮件模板';

COMMENT ON COLUMN notice_mail_template.id IS '主键ID';

COMMENT ON COLUMN notice_mail_template.tenant_id IS '所属租户';

COMMENT ON COLUMN notice_mail_template.version IS '乐观锁版本';

COMMENT ON COLUMN notice_mail_template.deleted IS '逻辑删除';

COMMENT ON COLUMN notice_mail_template.create_id IS '创建用户';

COMMENT ON COLUMN notice_mail_template.create_time IS '创建时间';

COMMENT ON COLUMN notice_mail_template.update_time IS '更新时间';

COMMENT ON COLUMN notice_mail_template.name IS '模板名称';

COMMENT ON COLUMN notice_mail_template.code IS '租户内有效模板编码';

COMMENT ON COLUMN notice_mail_template.subject IS '主题模板';

COMMENT ON COLUMN notice_mail_template.content_type IS 'HTML、TEXT、MARKDOWN';

COMMENT ON COLUMN notice_mail_template.content IS '模板源码';

COMMENT ON COLUMN notice_mail_template.variable_config IS '变量定义JSON';

COMMENT ON COLUMN notice_mail_template.usable IS '是否启用';

COMMENT ON COLUMN notice_mail_template.description IS '说明';

CREATE UNIQUE INDEX IF NOT EXISTS uk_notice_mail_template_code ON notice_mail_template (tenant_id,code) WHERE deleted=0;

CREATE TABLE IF NOT EXISTS notice_mail (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    version INT NOT NULL DEFAULT 1,
    deleted SMALLINT NOT NULL DEFAULT 0,
    create_id BIGINT NULL,
    create_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    config_id BIGINT NULL,
    template_id BIGINT NULL,
    subject VARCHAR(500) NULL,
    content_type VARCHAR(20) NULL,
    content TEXT NULL,
    variable_config TEXT NULL,
    common_params TEXT NULL,
    from_address VARCHAR(255) NULL,
    from_name VARCHAR(100) NULL,
    reply_to VARCHAR(255) NULL,
    business_type VARCHAR(100) NULL,
    business_id VARCHAR(128) NULL,
    request_id VARCHAR(128) NULL,
    send_status VARCHAR(30) NULL,
    scheduled_time TIMESTAMP(3) NULL,
    start_time TIMESTAMP(3) NULL,
    finish_time TIMESTAMP(3) NULL,
    recipient_count BIGINT NOT NULL DEFAULT 0,
    success_count BIGINT NOT NULL DEFAULT 0,
    failure_count BIGINT NOT NULL DEFAULT 0,
    failure_reason TEXT NULL,
    lease_token VARCHAR(64) NULL,
    lease_until TIMESTAMP(3) NULL,
    request_hash VARCHAR(64) NULL
);

COMMENT ON TABLE notice_mail IS '邮件发送任务';

COMMENT ON COLUMN notice_mail.id IS '主键ID';

COMMENT ON COLUMN notice_mail.tenant_id IS '所属租户';

COMMENT ON COLUMN notice_mail.version IS '乐观锁版本';

COMMENT ON COLUMN notice_mail.deleted IS '逻辑删除';

COMMENT ON COLUMN notice_mail.create_id IS '创建用户';

COMMENT ON COLUMN notice_mail.create_time IS '创建时间';

COMMENT ON COLUMN notice_mail.update_time IS '更新时间';

COMMENT ON COLUMN notice_mail.config_id IS '发件配置ID';

COMMENT ON COLUMN notice_mail.template_id IS '可选来源模板ID';

COMMENT ON COLUMN notice_mail.subject IS '主题模板快照';

COMMENT ON COLUMN notice_mail.content_type IS '正文格式快照';

COMMENT ON COLUMN notice_mail.content IS '正文模板快照';

COMMENT ON COLUMN notice_mail.variable_config IS '变量定义快照';

COMMENT ON COLUMN notice_mail.common_params IS '公共参数JSON';

COMMENT ON COLUMN notice_mail.from_address IS '发件地址快照';

COMMENT ON COLUMN notice_mail.from_name IS '发件名称快照';

COMMENT ON COLUMN notice_mail.reply_to IS '回复地址快照';

COMMENT ON COLUMN notice_mail.business_type IS '来源业务类型';

COMMENT ON COLUMN notice_mail.business_id IS '来源业务ID或批次号';

COMMENT ON COLUMN notice_mail.request_id IS '可选幂等请求号';

COMMENT ON COLUMN notice_mail.send_status IS '发送状态';

COMMENT ON COLUMN notice_mail.scheduled_time IS '计划发送时间';

COMMENT ON COLUMN notice_mail.start_time IS '首次开始发送时间';

COMMENT ON COLUMN notice_mail.finish_time IS '本轮处理完成时间';

COMMENT ON COLUMN notice_mail.recipient_count IS '收件人数';

COMMENT ON COLUMN notice_mail.success_count IS 'SMTP接受人数';

COMMENT ON COLUMN notice_mail.failure_count IS '最终失败人数';

COMMENT ON COLUMN notice_mail.failure_reason IS '任务整体失败原因';

COMMENT ON COLUMN notice_mail.lease_token IS '处理租约标识';

COMMENT ON COLUMN notice_mail.lease_until IS '处理租约到期时间';

COMMENT ON COLUMN notice_mail.request_hash IS '幂等请求内容摘要';

CREATE UNIQUE INDEX IF NOT EXISTS uk_notice_mail_request ON notice_mail (tenant_id, request_id);

CREATE INDEX IF NOT EXISTS idx_notice_mail_task ON notice_mail (send_status, lease_until, scheduled_time);

CREATE INDEX IF NOT EXISTS idx_notice_mail_business ON notice_mail (tenant_id, business_type, business_id);

CREATE TABLE IF NOT EXISTS notice_message_recipient (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    message_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    recipient_name VARCHAR(100) NULL,
    read_time TIMESTAMP(3) NULL,
    removed_time TIMESTAMP(3) NULL,
    create_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3)
);

COMMENT ON TABLE notice_message_recipient IS '站内消息接收记录';

COMMENT ON COLUMN notice_message_recipient.id IS '主键ID';

COMMENT ON COLUMN notice_message_recipient.tenant_id IS '所属租户';

COMMENT ON COLUMN notice_message_recipient.message_id IS '站内消息ID';

COMMENT ON COLUMN notice_message_recipient.user_id IS '接收用户ID';

COMMENT ON COLUMN notice_message_recipient.recipient_name IS '接收姓名快照';

COMMENT ON COLUMN notice_message_recipient.read_time IS '首次阅读时间';

COMMENT ON COLUMN notice_message_recipient.removed_time IS '从个人列表移除时间';

COMMENT ON COLUMN notice_message_recipient.create_time IS '创建时间';

COMMENT ON COLUMN notice_message_recipient.update_time IS '更新时间';

CREATE UNIQUE INDEX IF NOT EXISTS uk_notice_message_recipient ON notice_message_recipient (tenant_id, message_id, user_id);

CREATE INDEX IF NOT EXISTS idx_notice_message_user ON notice_message_recipient (tenant_id, user_id, create_time, id);

CREATE INDEX IF NOT EXISTS idx_notice_message_unread ON notice_message_recipient (tenant_id, user_id, read_time);

CREATE TABLE IF NOT EXISTS notice_mail_recipient (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    mail_id BIGINT NOT NULL,
    user_id BIGINT NULL,
    email VARCHAR(255) NOT NULL,
    recipient_name VARCHAR(100) NULL,
    params TEXT NULL,
    send_status VARCHAR(30) NULL,
    attempt_count INT NOT NULL DEFAULT 0,
    next_retry_time TIMESTAMP(3) NULL,
    last_attempt_time TIMESTAMP(3) NULL,
    sent_time TIMESTAMP(3) NULL,
    message_id VARCHAR(255) NULL,
    failure_reason TEXT NULL,
    retry_limit INT NOT NULL DEFAULT 3,
    create_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NULL DEFAULT CURRENT_TIMESTAMP(3)
);

COMMENT ON TABLE notice_mail_recipient IS '邮件收件及发送结果';

COMMENT ON COLUMN notice_mail_recipient.id IS '主键ID';

COMMENT ON COLUMN notice_mail_recipient.tenant_id IS '所属租户';

COMMENT ON COLUMN notice_mail_recipient.mail_id IS '邮件任务ID';

COMMENT ON COLUMN notice_mail_recipient.user_id IS '可选系统用户ID';

COMMENT ON COLUMN notice_mail_recipient.email IS '接收邮箱';

COMMENT ON COLUMN notice_mail_recipient.recipient_name IS '收件人名称';

COMMENT ON COLUMN notice_mail_recipient.params IS '个人变量JSON快照';

COMMENT ON COLUMN notice_mail_recipient.send_status IS '接收记录发送状态';

COMMENT ON COLUMN notice_mail_recipient.attempt_count IS '累计真实尝试次数，人工重试不清零';

COMMENT ON COLUMN notice_mail_recipient.next_retry_time IS '下次尝试时间';

COMMENT ON COLUMN notice_mail_recipient.last_attempt_time IS '最近尝试开始时间';

COMMENT ON COLUMN notice_mail_recipient.sent_time IS 'SMTP接受成功时间';

COMMENT ON COLUMN notice_mail_recipient.message_id IS 'SMTP Message-ID';

COMMENT ON COLUMN notice_mail_recipient.failure_reason IS '最近失败原因';

COMMENT ON COLUMN notice_mail_recipient.retry_limit IS '本轮累计尝试上限，人工重试追加预算';

COMMENT ON COLUMN notice_mail_recipient.create_time IS '创建时间';

COMMENT ON COLUMN notice_mail_recipient.update_time IS '更新时间';

CREATE UNIQUE INDEX IF NOT EXISTS uk_notice_mail_recipient ON notice_mail_recipient (tenant_id, mail_id, email);

CREATE INDEX IF NOT EXISTS idx_notice_mail_delivery ON notice_mail_recipient (tenant_id, mail_id, send_status, next_retry_time);


-- 为已存在租户的infra应用添加菜单；新租户继续复用现有模板复制机制。

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),0,a.id,a.tenant_id,'通知中心',0,'notice','lucide:bell','','',20,'web',1,1,0,1
FROM upm_application a WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.menu_url='notice');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'通知管理',1,'manage','lucide:send','notice/manage/index',NULL,1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='notice' WHERE a.code='infra' AND a.deleted=0 AND p.permission_type=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.menu_url='manage');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'邮件配置',1,'config','ant-design:setting-outlined','notice/config/index','notice:mail-config:list',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='notice' WHERE a.code='infra' AND a.deleted=0 AND p.permission_type=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-config:list');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'邮件模板',1,'template','lucide:panels-top-left','notice/template/index','notice:mail-template:list',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='notice' WHERE a.code='infra' AND a.deleted=0 AND p.permission_type=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-template:list');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'站内列表',2,'','','','notice:message:list',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:message:list');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'编辑站内消息',2,'','','','notice:message:edit',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:message:edit');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'发布站内消息',2,'','','','notice:message:publish',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:message:publish');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'删除站内消息',2,'','','','notice:message:delete',4,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:message:delete');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'邮件列表',2,'','','','notice:mail:list',5,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail:list');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'编辑邮件',2,'','','','notice:mail:edit',6,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail:edit');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'发送重试邮件',2,'','','','notice:mail:send',7,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail:send');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'删除邮件',2,'','','','notice:mail:delete',8,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='manage' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/manage/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail:delete');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'编辑邮件配置',2,'','','','notice:mail-config:edit',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='config' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/config/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-config:edit');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'删除邮件配置',2,'','','','notice:mail-config:delete',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='config' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/config/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-config:delete');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'授权发件配置',2,'','','','notice:mail-config:grant',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='config' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/config/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-config:grant');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'编辑模板',2,'','','','notice:mail-template:edit',1,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='template' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/template/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-template:edit');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'删除模板',2,'','','','notice:mail-template:delete',2,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='template' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/template/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-template:delete');

INSERT INTO upm_permission (id,parent_id,app_id,tenant_id,permission_name,permission_type,menu_url,menu_icon,component,permission_code,sort_number,device,operable,usable,deleted,version)
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'测试邮件',2,'','','','notice:mail-template:test',3,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.device='web' AND p.deleted=0 AND p.menu_url='template' WHERE a.code='infra' AND a.deleted=0 AND p.component='notice/template/index' AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='notice:mail-template:test');

UPDATE upm_permission p SET source_id=base.id FROM upm_application a,upm_application base_app,upm_permission base
WHERE p.app_id=a.id AND a.code='infra' AND p.tenant_id<>1 AND p.source_id IS NULL AND p.deleted=0
AND base_app.tenant_id=1 AND base_app.code='infra' AND base_app.deleted=0 AND base.app_id=base_app.id
AND base.tenant_id=1 AND base.device='web' AND base.deleted=0
AND ((p.permission_type=2 AND p.permission_code=base.permission_code) OR (p.permission_type<>2 AND p.menu_url=base.menu_url AND p.component=base.component AND base.permission_type=p.permission_type))
AND ((p.menu_url='notice' AND p.permission_type=0) OR p.component IN ('notice/manage/index','notice/config/index','notice/template/index') OR p.permission_code LIKE 'notice:%');

INSERT INTO upm_role_permission (role_id,permission_id,tenant_id,device)
SELECT r.id,p.id,r.tenant_id,'web' FROM upm_role r JOIN upm_permission p ON p.tenant_id=r.tenant_id
JOIN upm_application a ON a.id=p.app_id AND a.code='infra' AND a.deleted=0
WHERE r.deleted=0 AND r.role_code IN ('platformAdmin','tenantAdmin') AND p.deleted=0 AND p.device='web'
AND (p.permission_code LIKE 'notice:%' OR p.component IN ('notice/manage/index','notice/config/index','notice/template/index') OR p.menu_url='notice')
AND NOT EXISTS (SELECT 1 FROM upm_role_permission x WHERE x.role_id=r.id AND x.permission_id=p.id AND x.tenant_id=r.tenant_id);
-- 核验：6张notice表；infra应用通知中心、通知管理、邮件配置、邮件模板；管理员重新登录刷新权限。

COMMENT ON COLUMN upm_tenant_login_policy.mfa_policy IS '双因素认证策略 OPTIONAL / ADMIN_REQUIRED / ALL_REQUIRED';
COMMENT ON COLUMN upm_tenant_login_policy.mfa_max_failures IS '二次验证连续失败上限';
COMMENT ON COLUMN upm_tenant_login_policy.mfa_lock_minutes IS '二次验证锁定分钟数';

-- 用户验证器绑定，解除绑定及管理员重置采用物理删除。
CREATE TABLE upm_user_mfa (
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    mfa_type VARCHAR(16) NOT NULL DEFAULT 'TOTP',
    secret_cipher VARCHAR(256) NOT NULL,
    recovery_codes VARCHAR(640) NOT NULL,
    last_used_step BIGINT NOT NULL,
    bind_time TIMESTAMP(3) NOT NULL,
    last_verify_time TIMESTAMP(3) NOT NULL,
    version INT NOT NULL DEFAULT 1,
    create_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    update_time TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    CONSTRAINT uk_user_mfa_tenant_user UNIQUE (tenant_id, user_id)
);
COMMENT ON TABLE upm_user_mfa IS '用户验证器绑定';
COMMENT ON COLUMN upm_user_mfa.id IS '主键';
COMMENT ON COLUMN upm_user_mfa.tenant_id IS '租户ID';
COMMENT ON COLUMN upm_user_mfa.user_id IS '用户ID';
COMMENT ON COLUMN upm_user_mfa.mfa_type IS '认证器类型';
COMMENT ON COLUMN upm_user_mfa.secret_cipher IS '验证器种子密文';
COMMENT ON COLUMN upm_user_mfa.recovery_codes IS '剩余的一次性恢复码摘要';
COMMENT ON COLUMN upm_user_mfa.last_used_step IS '已使用的最大时间步';
COMMENT ON COLUMN upm_user_mfa.bind_time IS '最后绑定时间';
COMMENT ON COLUMN upm_user_mfa.last_verify_time IS '最后验证时间';
COMMENT ON COLUMN upm_user_mfa.version IS '乐观锁版本';
COMMENT ON COLUMN upm_user_mfa.create_time IS '创建时间';
COMMENT ON COLUMN upm_user_mfa.update_time IS '更新时间';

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
    id BIGINT NOT NULL PRIMARY KEY,
    tenant_id BIGINT NOT NULL,
    name VARCHAR(80) NOT NULL,
    kind VARCHAR(16) NOT NULL,
    access_mode VARCHAR(16) NOT NULL DEFAULT 'PRIVATE',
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
COMMENT ON COLUMN file_platform_config.access_mode IS '文件访问方式，PRIVATE 临时授权链接，PUBLIC 公开读取';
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
    public_code VARCHAR(36),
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
COMMENT ON COLUMN file_info.public_code IS '本地文件公开访问标识，首次分享时生成，全局唯一';
CREATE UNIQUE INDEX IF NOT EXISTS uk_file_info_public_code ON file_info (public_code);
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
SELECT (SELECT COALESCE(MAX(id),0) FROM upm_permission)+ROW_NUMBER() OVER (ORDER BY a.tenant_id,a.id),p.id,a.id,a.tenant_id,'分享文件链接',2,'','','','file:list:share',6,'web',1,1,0,1
FROM upm_application a JOIN upm_permission p ON p.app_id=a.id AND p.tenant_id=a.tenant_id AND p.deleted=0 AND p.device='web' AND p.component='file/list/index'
WHERE a.code='infra' AND a.deleted=0 AND NOT EXISTS (SELECT 1 FROM upm_permission x WHERE x.app_id=a.id AND x.tenant_id=a.tenant_id AND x.device='web' AND x.deleted=0 AND x.permission_code='file:list:share');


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

-- 第三方组织同步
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
