-- 用户状态分类。已有数据库执行，可在部分列已创建后继续执行。
ALTER TABLE upm_user ADD COLUMN IF NOT EXISTS disable_type SMALLINT;
ALTER TABLE upm_user ADD COLUMN IF NOT EXISTS disable_reason VARCHAR(500);
ALTER TABLE upm_user ADD COLUMN IF NOT EXISTS remark VARCHAR(500);
COMMENT ON COLUMN upm_user.disable_type IS '不可用原因分类 1-停用 2-离职 3-封禁';
COMMENT ON COLUMN upm_user.disable_reason IS '停用、离职或封禁原因';
COMMENT ON COLUMN upm_user.remark IS '用户管理备注';

-- 不覆盖已设置的离职或封禁分类。
UPDATE upm_user SET disable_type = 1 WHERE usable = 0 AND disable_type IS NULL;
