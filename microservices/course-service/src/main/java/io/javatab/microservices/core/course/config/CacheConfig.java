package io.javatab.microservices.core.course.config;

import org.springframework.cache.annotation.EnableCaching;
import org.springframework.context.annotation.Configuration;

@Configuration
@EnableCaching
public class CacheConfig {
    // Enables Spring's annotation-driven cache management capability.
}
