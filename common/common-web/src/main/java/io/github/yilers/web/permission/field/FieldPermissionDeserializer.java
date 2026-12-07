package io.github.yilers.web.permission.field;

import io.github.yilers.api.permission.field.FieldDefinition;
import io.github.yilers.api.permission.field.FieldPermission;
import tools.jackson.core.JsonParser;
import tools.jackson.core.JsonToken;
import tools.jackson.databind.BeanDescription;
import tools.jackson.databind.DeserializationConfig;
import tools.jackson.databind.DeserializationContext;
import tools.jackson.databind.PropertyName;
import tools.jackson.databind.ValueDeserializer;
import tools.jackson.databind.deser.ValueDeserializerModifier;
import tools.jackson.databind.deser.bean.BeanDeserializerBase;
import tools.jackson.databind.deser.std.DelegatingDeserializer;

import java.util.LinkedHashMap;

/** 使用 Jackson 实际绑定的属性名，兼容命名策略、别名和嵌套 DTO。 */
class FieldPermissionDeserializer extends ValueDeserializerModifier {

    @Override
    public ValueDeserializer<?> modifyDeserializer(DeserializationConfig config, BeanDescription.Supplier description,
                                                   ValueDeserializer<?> deserializer) {
        if (!(deserializer instanceof BeanDeserializerBase bean)) {
            return deserializer;
        }
        if (description.get().findProperties().stream().anyMatch(property -> property.getPrimaryMember() != null
                && property.getPrimaryMember().hasAnnotation(FieldPermission.class))) {
            return new ProtectedBean(bean);
        }
        return deserializer;
    }

    private static class ProtectedBean extends DelegatingDeserializer {

        ProtectedBean(ValueDeserializer<?> delegate) {
            super(delegate);
        }

        @Override
        protected ValueDeserializer<?> newDelegatingInstance(ValueDeserializer<?> delegate) {
            return new ProtectedBean(delegate);
        }

        @Override
        public Object deserialize(JsonParser parser, DeserializationContext context) {
            var input = FieldPermissionRequestAdvice.currentInput();
            if (input == null || !input.isReading() || !parser.hasToken(JsonToken.START_OBJECT)
                    || !(_delegatee instanceof BeanDeserializerBase bean)) {
                return super.deserialize(parser, context);
            }
            var submitted = new LinkedHashMap<String, FieldDefinition>();
            try (var buffer = context.bufferAsCopyOfValue(parser);
                 var propertyParser = buffer.asParserOnFirstToken(context, parser)) {
                while (propertyParser.nextToken() == JsonToken.PROPERTY_NAME) {
                    var property = bean.findProperty(PropertyName.construct(propertyParser.currentName()));
                    if (property != null) {
                        var annotation = property.getAnnotation(FieldPermission.class);
                        if (annotation != null) {
                            submitted.put(property.getName(), FieldDefinition.from(annotation));
                        }
                    }
                    propertyParser.nextToken();
                    propertyParser.skipChildren();
                }
                try (var replay = buffer.asParserOnFirstToken(context, parser)) {
                    Object value = super.deserialize(replay, context);
                    if (!submitted.isEmpty()) {
                        input.record(value, submitted);
                    }
                    return value;
                }
            }
        }
    }
}
