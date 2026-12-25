package io.github.yilers.upm.enums;

import com.baomidou.mybatisplus.annotation.EnumValue;
import com.fasterxml.jackson.annotation.JsonValue;
import lombok.Getter;
import lombok.RequiredArgsConstructor;

/** 用户不可用时的原因分类，登录和鉴权仍统一判断 usable。 */
@Getter
@RequiredArgsConstructor
public enum UserDisableTypeEnum {
    MANUAL(1, "停用"),
    RESIGNED(2, "离职"),
    BANNED(3, "封禁");

    @EnumValue
    @JsonValue
    private final int code;
    private final String description;
}
