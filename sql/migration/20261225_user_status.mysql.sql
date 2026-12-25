-- 用户状态分类。已有数据库执行，可在部分列已创建后继续执行。

SET @ddl = IF(EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = DATABASE() AND table_name = 'upm_user' AND column_name = 'disable_type'
), 'SELECT 1', 'ALTER TABLE upm_user ADD COLUMN disable_type TINYINT COMMENT ''不可用原因分类 1-停用 2-离职 3-封禁''');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @ddl = IF(EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = DATABASE() AND table_name = 'upm_user' AND column_name = 'disable_reason'
), 'SELECT 1', 'ALTER TABLE upm_user ADD COLUMN disable_reason VARCHAR(500) COMMENT ''停用、离职或封禁原因''');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @ddl = IF(EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = DATABASE() AND table_name = 'upm_user' AND column_name = 'remark'
), 'SELECT 1', 'ALTER TABLE upm_user ADD COLUMN remark VARCHAR(500) COMMENT ''用户管理备注''');
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- 不覆盖已设置的离职或封禁分类。
UPDATE upm_user SET disable_type = 1 WHERE usable = 0 AND disable_type IS NULL;
