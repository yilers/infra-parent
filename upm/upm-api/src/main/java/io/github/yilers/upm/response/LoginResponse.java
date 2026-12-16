package io.github.yilers.upm.response;

import io.github.yilers.upm.enums.LoginStatus;
import io.swagger.v3.oas.annotations.media.Schema;
import lombok.Data;

import java.util.List;

@Data
public class LoginResponse {
    public String tokenName;
    public String tokenValue;
    public Boolean isLogin;
    public Object loginId;
    public String loginType;
    public long tokenTimeout;
    public long sessionTimeout;
    public long tokenSessionTimeout;
    public long tokenActiveTimeout;
    public String loginDeviceType;
    public String tag;

    private String name;

    @Schema(description = "登录阶段，仅 SUCCESS 签发令牌")
    private LoginStatus loginStatus;

    @Schema(description = "二次认证临时凭证，有效期五分钟")
    private String challengeId;

    @Schema(description = "仅强制首次绑定时返回的验证器配置")
    private MfaEnrollment enrollment;

    @Schema(description = "仅绑定成功后一次性返回的恢复码")
    private List<String> recoveryCodes;

}
