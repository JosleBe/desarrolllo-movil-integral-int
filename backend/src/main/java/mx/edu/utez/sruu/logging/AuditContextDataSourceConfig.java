package mx.edu.utez.sruu.logging;

import javax.sql.DataSource;

import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Envuelve el DataSource de Spring Boot (Hikari) con {@link AuditContextDataSource}. */
@Configuration(proxyBeanMethods = false)
class AuditContextDataSourceConfig {

    @Bean
    static BeanPostProcessor auditContextDataSourcePostProcessor() {
        return new BeanPostProcessor() {
            @Override
            public Object postProcessAfterInitialization(Object bean, String beanName) {
                if (bean instanceof DataSource ds && !(bean instanceof AuditContextDataSource)) {
                    return new AuditContextDataSource(ds);
                }
                return bean;
            }
        };
    }
}
