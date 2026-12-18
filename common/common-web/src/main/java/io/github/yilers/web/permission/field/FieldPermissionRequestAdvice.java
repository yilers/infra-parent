package io.github.yilers.web.permission.field;

import io.github.yilers.api.permission.field.FieldDefinition;
import io.github.yilers.api.permission.field.FieldOperation;
import lombok.RequiredArgsConstructor;
import org.springframework.core.MethodParameter;
import org.springframework.http.HttpInputMessage;
import org.springframework.http.converter.HttpMessageConverter;
import org.springframework.http.converter.json.JacksonJsonHttpMessageConverter;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.context.request.RequestAttributes;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.servlet.mvc.method.annotation.RequestBodyAdviceAdapter;

import java.lang.reflect.Type;
import java.util.HashSet;
import java.util.IdentityHashMap;
import java.util.Map;
import java.util.Set;

/** 只在读取 MVC JSON 请求体时采集字段，避免影响缓存或内部 JSON 的反序列化。 */
@ControllerAdvice
@RequiredArgsConstructor
public class FieldPermissionRequestAdvice extends RequestBodyAdviceAdapter {

    private static final String INPUT_ATTR = FieldPermissionRequestAdvice.class.getName();

    private final FieldPermissionService fieldPermissionService;

    @Override
    public boolean supports(MethodParameter parameter, Type targetType,
                            Class<? extends HttpMessageConverter<?>> converterType) {
        return JacksonJsonHttpMessageConverter.class.isAssignableFrom(converterType);
    }

    @Override
    public HttpInputMessage beforeBodyRead(HttpInputMessage message, MethodParameter parameter, Type targetType,
                                           Class<? extends HttpMessageConverter<?>> converterType) {
        var attributes = RequestContextHolder.currentRequestAttributes();
        attributes.setAttribute(INPUT_ATTR, new Input(), RequestAttributes.SCOPE_REQUEST);
        return message;
    }

    @Override
    public Object afterBodyRead(Object body, HttpInputMessage message, MethodParameter parameter, Type targetType,
                                Class<? extends HttpMessageConverter<?>> converterType) {
        var input = currentInput();
        if (input != null) {
            input.reading = false;
            for (FieldDefinition field : input.fields) {
                fieldPermissionService.checkPermission(field.key(), field.fieldName(), FieldOperation.UPDATE);
            }
        }
        return body;
    }

    static Input currentInput() {
        var attributes = RequestContextHolder.getRequestAttributes();
        return attributes == null ? null : (Input) attributes.getAttribute(INPUT_ATTR, RequestAttributes.SCOPE_REQUEST);
    }

    static class Input {
        private final Map<Object, Set<String>> submitted = new IdentityHashMap<>();
        private final Set<FieldDefinition> fields = new HashSet<>();
        private boolean reading = true;

        boolean isReading() {
            return reading;
        }

        void record(Object bean, Map<String, FieldDefinition> properties) {
            submitted.put(bean, Set.copyOf(properties.keySet()));
            fields.addAll(properties.values());
        }

        boolean contains(Object bean, String propertyName) {
            return submitted.getOrDefault(bean, Set.of()).contains(propertyName);
        }
    }
}
