package io.github.yilers.web.permission.field;

import io.github.yilers.api.permission.field.*;
import org.springframework.boot.jackson.autoconfigure.JsonMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import tools.jackson.core.JsonGenerator;
import tools.jackson.databind.*;
import tools.jackson.databind.module.SimpleModule;
import tools.jackson.databind.ser.BeanPropertyWriter;
import tools.jackson.databind.ser.ValueSerializerModifier;

import java.util.List;

/** Jackson 3字段权限扩展；仅改变写出的JSON，不清空或覆盖VO原值。 */
@Configuration(proxyBeanMethods = false)
public class FieldPermissionJacksonConfig {

    @Bean
    public JsonMapperBuilderCustomizer fieldPermissionCustomizer(FieldPermissionService fieldPermissionService) {
        return builder -> {
            var module = new SimpleModule("field-permission");
            module.setSerializerModifier(new ValueSerializerModifier() {
                @Override
                public List<BeanPropertyWriter> changeProperties(SerializationConfig config,
                        BeanDescription.Supplier bean, List<BeanPropertyWriter> properties) {
                    return properties.stream().map(property -> {
                        var annotation = property.getAnnotation(FieldPermission.class);
                        return annotation == null ? property : new ProtectedWriter(property, annotation, fieldPermissionService);
                    }).toList();
                }
            });
            module.setDeserializerModifier(new FieldPermissionDeserializer());
            builder.addModule(module);
        };
    }

    private static class ProtectedWriter extends BeanPropertyWriter {
        private final String key;
        private final FieldPermissionService fieldPermissionService;

        ProtectedWriter(BeanPropertyWriter original, FieldPermission annotation, FieldPermissionService fieldPermissionService) {
            super(original);
            this.key = FieldDefinition.from(annotation).key();
            this.fieldPermissionService = fieldPermissionService;
        }

        @Override
        public void serializeAsProperty(Object bean, JsonGenerator generator, SerializationContext context) throws Exception {
            var access = fieldPermissionService.getPermission(key);
            if (access.viewMode() == FieldViewMode.FULL) {
                super.serializeAsProperty(bean, generator, context);
            } else if (access.viewMode() == FieldViewMode.MASKED) {
                generator.writeName(getName());
                String value = FieldMaskRule.mask(get(bean), access.maskRules());
                if (value == null) {
                    generator.writeNull();
                } else {
                    generator.writeString(value);
                }
            }
        }

        @Override
        public void serializeAsElement(Object bean, JsonGenerator generator, SerializationContext context) throws Exception {
            var access = fieldPermissionService.getPermission(key);
            if (access.viewMode() == FieldViewMode.FULL) {
                super.serializeAsElement(bean, generator, context);
            } else if (access.viewMode() == FieldViewMode.MASKED) {
                String value = FieldMaskRule.mask(get(bean), access.maskRules());
                if (value == null) {
                    generator.writeNull();
                } else {
                    generator.writeString(value);
                }
            } else {
                generator.writeNull();
            }
        }
    }
}
