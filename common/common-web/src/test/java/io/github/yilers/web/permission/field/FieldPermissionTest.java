package io.github.yilers.web.permission.field;

import com.fasterxml.jackson.annotation.JsonAlias;
import io.github.yilers.api.permission.field.*;
import io.github.yilers.web.exception.CommonException;
import io.github.yilers.web.i18n.CommonMessage;
import org.junit.jupiter.api.Test;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.beans.factory.support.DefaultListableBeanFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.converter.json.JacksonJsonHttpMessageConverter;
import org.springframework.web.bind.annotation.*;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import tools.jackson.databind.json.JsonMapper;

import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;

/** 验证序列化边界及写入边界，不依赖UPM或数据库。 */
class FieldPermissionTest {
    private static final String KEY = "system:user:phone";
    private final AtomicReference<Map<String, FieldAccess>> access = new AtomicReference<>(Map.of());
    private final FieldPermissionService fieldPermissionService = createFieldPermissionService();

    private FieldPermissionService createFieldPermissionService() {
        var factory = new DefaultListableBeanFactory();
        factory.registerSingleton("policy", (FieldPermissionProvider) access::get);
        return new FieldPermissionService(factory.getBeanProvider(FieldPermissionProvider.class));
    }

    @Test
    void checksFullAccessAndKeepsOperationSpecificMessages() {
        assertTrue(fieldPermissionService.getPermissions().isEmpty());
        assertEquals(FieldAccess.FULL, fieldPermissionService.getPermission(KEY));
        assertTrue(fieldPermissionService.hasPermission(KEY));
        assertDoesNotThrow(() -> fieldPermissionService.checkPermission(KEY, "手机号"));

        for (var restriction : List.of(FieldAccess.HIDDEN, masked(FieldMaskRule.Mode.FROM_START, 4, 7, null))) {
            access.set(Map.of(KEY, restriction));
            assertEquals(restriction, fieldPermissionService.getPermission(KEY));
            assertFalse(fieldPermissionService.hasPermission(KEY));
            assertEquals(CommonMessage.FIELD_ACCESS_FORBIDDEN, assertThrows(CommonException.class,
                    () -> fieldPermissionService.checkPermission(KEY, "手机号")).getMessageCode());
            assertEquals(CommonMessage.FIELD_QUERY_FORBIDDEN, assertThrows(CommonException.class,
                    () -> fieldPermissionService.checkPermission(KEY, "手机号", FieldOperation.QUERY)).getMessageCode());
            assertEquals(CommonMessage.FIELD_WRITE_FORBIDDEN, assertThrows(CommonException.class,
                    () -> fieldPermissionService.checkPermission(KEY, "手机号", FieldOperation.UPDATE)).getMessageCode());
        }
    }

    @Test
    void deniesAccessWithoutProvider() {
        var factory = new DefaultListableBeanFactory();
        var service = new FieldPermissionService(factory.getBeanProvider(FieldPermissionProvider.class));
        assertEquals(FieldAccess.HIDDEN, service.getPermission(KEY));
        assertFalse(service.hasPermission(KEY));
        assertThrows(CommonException.class, () -> service.checkPermission(KEY, "手机号"));
    }

    private JsonMapper mapper() {
        var builder = JsonMapper.builder();
        new FieldPermissionJacksonConfig().fieldPermissionCustomizer(fieldPermissionService).customize(builder);
        return builder.build();
    }

    @Test
    void nestedResponseUsesCurrentPolicyWithoutMutatingSharedObjects() {
        var person = new Contact("张三", "13812345678");
        var mapper = mapper();
        var payload = Map.of("records", List.of(person));
        assertEquals("13812345678", mapper.valueToTree(payload).get("records").get(0).get("phone").asString());
        access.set(Map.of(KEY, FieldAccess.HIDDEN));
        assertFalse(mapper.writeValueAsString(payload).contains("phone"));
        access.set(Map.of(KEY, masked(FieldMaskRule.Mode.FROM_START, 4, 7, null)));
        assertEquals("138****5678", mapper.valueToTree(payload).get("records").get(0).get("phone").asString());
        access.set(Map.of(KEY, FieldAccess.FULL));
        assertEquals("13812345678", mapper.valueToTree(payload).get("records").get(0).get("phone").asString());
        assertEquals("13812345678", person.phone());
        assertEquals("张三", mapper.valueToTree(payload).get("records").get(0).get("name").asString());
    }

    @Test
    void noProviderDefaultsToHiddenOnlyForAnnotatedFields() {
        var factory = new DefaultListableBeanFactory();
        var builder = JsonMapper.builder();
        new FieldPermissionJacksonConfig().fieldPermissionCustomizer(
                new FieldPermissionService(factory.getBeanProvider(FieldPermissionProvider.class))).customize(builder);
        assertEquals("{\"name\":\"张三\"}", builder.build().writeValueAsString(new Contact("张三", "13812345678")));
    }

    @Test
    void mvcUsesActualJsonPresenceForNullableAndNestedFields() throws Exception {
        var mvc = MockMvcBuilders.standaloneSetup(new InputEndpoint())
                .setControllerAdvice(new FieldPermissionRequestAdvice(fieldPermissionService))
                .setMessageConverters(new JacksonJsonHttpMessageConverter(mapper()))
                .build();
        access.set(Map.of(KEY, FieldAccess.HIDDEN));
        mvc.perform(post("/contact").contentType("application/json").content("{\"name\":\"A\"}"))
                .andExpect(status().isOk()).andExpect(content().string("false"));
        mvc.perform(post("/contact").contentType("application/json").content("{\"mobile\":null}"))
                .andExpect(status().isForbidden());
        mvc.perform(post("/contacts").contentType("application/json")
                .content("[{\"name\":\"A\"},{\"phone\":\"13812345678\"}]"))
                .andExpect(status().isForbidden());
        mvc.perform(post("/required").contentType("application/json").content("{}"))
                .andExpect(status().isBadRequest());
        access.set(Map.of());
        mvc.perform(post("/contact").contentType("application/json").content("{\"phone\":null}"))
                .andExpect(status().isOk()).andExpect(content().string("true"));
    }

    @Test
    void overlappingRoleRulesTakeTheMostRestrictiveResult() {
        var first = masked(FieldMaskRule.Mode.FROM_START, 1, 2, null);
        var last = masked(FieldMaskRule.Mode.FROM_END, 1, 2, null);
        assertEquals(first, first.restrict(FieldAccess.FULL));
        var merged = first.restrict(last);
        assertEquals("**3456**", FieldMaskRule.mask("12345678", merged.maskRules()));
        assertEquals(FieldAccess.HIDDEN, merged.restrict(FieldAccess.HIDDEN));
        assertEquals("***", FieldMaskRule.mask("1", merged.maskRules()));
        assertEquals("12**56", FieldMaskRule.mask("123456", masked(FieldMaskRule.Mode.MIDDLE, null, null, 2).maskRules()));
    }

    private FieldAccess masked(FieldMaskRule.Mode mode, Integer start, Integer end, Integer count) {
        return new FieldAccess(FieldViewMode.MASKED, List.of(new FieldMaskRule(mode, start, end, count)));
    }

    public record Contact(String name,
            @JsonAlias("mobile")
            @FieldPermission(resource = "system:user", resourceName = "用户", field = "phone", fieldName = "手机号")
            String phone) { }

    public record RequiredContact(
            @NotBlank
            @FieldPermission(resource = "system:user", resourceName = "用户", field = "phone", fieldName = "手机号")
            String phone) { }

    @RestController
    static class InputEndpoint {
        @PostMapping("/contact")
        public boolean contact(@RequestBody Contact contact) {
            return FieldPermissionService.wasSubmitted(contact, "phone");
        }

        @PostMapping("/contacts")
        public String contacts(@RequestBody List<Contact> contacts) {
            return "ok";
        }

        @PostMapping("/required")
        public String required(@Valid @RequestBody RequiredContact contact) {
            return "ok";
        }

        @ExceptionHandler(CommonException.class)
        @ResponseStatus(HttpStatus.FORBIDDEN)
        public void permissionDenied() {
        }
    }
}
