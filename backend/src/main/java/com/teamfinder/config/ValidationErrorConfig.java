package com.teamfinder.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.servlet.HandlerExceptionResolver;
import org.springframework.web.servlet.ModelAndView;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.util.List;

@Configuration(proxyBeanMethods = false)
class ValidationErrorConfig implements WebMvcConfigurer {
    @Override
    public void extendHandlerExceptionResolvers(List<HandlerExceptionResolver> resolvers) {
        // Spring's default resolver logs the exception, including rejected field values.
        resolvers.addFirst((request, response, handler, exception) -> {
            if (!(exception instanceof MethodArgumentNotValidException validationError)) {
                return null;
            }

            if (!response.isCommitted()) {
                try {
                    response.sendError(validationError.getStatusCode().value(),
                            validationError.getBody().getDetail());
                } catch (IOException error) {
                    throw new UncheckedIOException(error);
                }
            }
            return new ModelAndView();
        });
    }
}
