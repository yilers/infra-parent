package io.github.yilers.upm.handler;

import cn.hutool.v7.extra.spring.cglib.CglibUtil;
import io.github.yilers.api.permission.field.*;
import io.github.yilers.upm.request.UserBatchAddRequest;
import io.github.yilers.upm.request.UserRequest;
import io.github.yilers.upm.response.UserInfoResponse;
import io.github.yilers.upm.response.UserManagementResponse;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.web.permission.field.FieldPermissionJacksonConfig;
import io.github.yilers.web.permission.field.FieldPermissionRequestAdvice;
import io.github.yilers.web.permission.field.FieldPermissionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.support.DefaultListableBeanFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.converter.json.JacksonJsonHttpMessageConverter;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.*;
import tools.jackson.databind.json.JsonMapper;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class UserFieldRequestTest {

    @Test
    void userManagementGetterAnnotationsApplyWithoutChangingPersonalInfo() {
        var json = mapper(createFieldPermissionService());
        var original = new UserInfoResponse();
        original.setPhone("13812345678");
        original.setEmail("a@example.com");
        var response = CglibUtil.copy(original, UserManagementResponse.class);
        assertEquals("138****5678", json.valueToTree(response).get("phone").asString());
        assertFalse(json.valueToTree(response).has("email"));
        assertEquals("13812345678", original.getPhone());
        assertEquals("a@example.com", json.valueToTree(original).get("email").asString());
    }

    @Test
    void protectsUserRequestAndNestedBatchRowsWithTheSamePolicy() throws Exception {
        var fieldPermissionService = createFieldPermissionService();
        var mvc = MockMvcBuilders.standaloneSetup(new RequestEndpoint())
                .setControllerAdvice(new FieldPermissionRequestAdvice(fieldPermissionService))
                .setMessageConverters(new JacksonJsonHttpMessageConverter(mapper(fieldPermissionService)))
                .build();

        mvc.perform(post("/user").contentType("application/json").content("{\"name\":\"张三\"}"))
                .andExpect(status().isOk());
        mvc.perform(post("/user").contentType("application/json").content("{\"phone\":\"13812345678\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(post("/user").contentType("application/json").content("{\"email\":null}"))
                .andExpect(status().isForbidden());
        mvc.perform(post("/batch").contentType("application/json")
                        .content("{\"users\":[{\"name\":\"张三\"},{\"email\":\"a@example.com\"}]}"))
                .andExpect(status().isForbidden());
    }

    private FieldPermissionService createFieldPermissionService() {
        var beans = new DefaultListableBeanFactory();
        beans.registerSingleton("policy", (FieldPermissionProvider) () -> Map.of(
                "system:user:phone", new FieldAccess(FieldViewMode.MASKED,
                        List.of(new FieldMaskRule(FieldMaskRule.Mode.FROM_START, 4, 7, null))),
                "system:user:email", FieldAccess.HIDDEN));
        return new FieldPermissionService(beans.getBeanProvider(FieldPermissionProvider.class));
    }

    private JsonMapper mapper(FieldPermissionService fieldPermissionService) {
        var builder = JsonMapper.builder();
        new FieldPermissionJacksonConfig().fieldPermissionCustomizer(fieldPermissionService).customize(builder);
        return builder.build();
    }

    @RestController
    static class RequestEndpoint {
        @PostMapping("/user")
        public void user(@RequestBody UserRequest request) { }

        @PostMapping("/batch")
        public void batch(@RequestBody UserBatchAddRequest request) { }

        @ExceptionHandler(CommonException.class)
        @ResponseStatus(HttpStatus.FORBIDDEN)
        public void forbidden() { }
    }
}
