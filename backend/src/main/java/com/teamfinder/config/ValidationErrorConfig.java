package com.teamfinder.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.MediaType;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.servlet.HandlerExceptionResolver;
import org.springframework.web.servlet.ModelAndView;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;

@Configuration(proxyBeanMethods = false)
class ValidationErrorConfig implements WebMvcConfigurer {
    private final ObjectMapper objectMapper;

    ValidationErrorConfig(ObjectMapper objectMapper) {
        this.objectMapper = objectMapper;
    }

    @Override
    public void extendHandlerExceptionResolvers(List<HandlerExceptionResolver> resolvers) {
        // Spring's default resolver logs the exception, including rejected field values.
        resolvers.addFirst((request, response, handler, exception) -> {
            if (!(exception instanceof MethodArgumentNotValidException validationError)) {
                return null;
            }

            if (!response.isCommitted()) {
                var message = validationError.getBindingResult().getFieldErrors().stream()
                        .map(FieldError::getDefaultMessage)
                        .filter(text -> text != null && !text.isBlank())
                        .findFirst()
                        .orElse("Проверь корректность введённых данных");
                response.setStatus(validationError.getStatusCode().value());
                response.setContentType(MediaType.APPLICATION_JSON_VALUE);
                response.setCharacterEncoding(StandardCharsets.UTF_8.name());
                try {
                    objectMapper.writeValue(response.getWriter(), Map.of("message", message));
                } catch (IOException error) {
                    throw new UncheckedIOException(error);
                }
            }
            return new ModelAndView();
        });
    }
}
