package io.github.yilers.upm.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.baomidou.mybatisplus.annotation.Version;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDateTime;

/** 用户验证器绑定记录。物理删除即解除绑定，不单独维护启用标记，不向接口直接返回。 */
@Getter
@Setter
@TableName("upm_user_mfa")
public class UserMfa {
    @TableId(type = IdType.ASSIGN_ID)
    private Long id;
    private Long tenantId;
    private Long userId;
    /** 认证器类型，当前仅支持 TOTP。 */
    private String mfaType;
    /** 独立主密钥加密后的验证器种子。 */
    private String secretCipher;
    /** 仅保存尚未使用的高熵恢复码摘要。 */
    private String recoveryCodes;
    /** 已消费的最大时间步，防止同一验证码重复登录。 */
    private Long lastUsedStep;
    private LocalDateTime bindTime;
    private LocalDateTime lastVerifyTime;
    @Version
    private Integer version;
    private LocalDateTime createTime;
    private LocalDateTime updateTime;
}
