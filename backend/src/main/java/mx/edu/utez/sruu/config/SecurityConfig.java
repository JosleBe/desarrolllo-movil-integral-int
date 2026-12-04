package mx.edu.utez.sruu.config;

import java.util.List;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.server.resource.web.authentication.BearerTokenAuthenticationFilter;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import mx.edu.utez.sruu.logging.AuthenticatedUserMdcFilter;
import mx.edu.utez.sruu.logging.RequestContext;

/**
 * API sin estado: cada endpoint privado exige un JWT válido y no revocado.
 * Las rutas públicas se listan explícitamente.
 */
@Configuration(proxyBeanMethods = false)
class SecurityConfig {

    @Bean
    SecurityFilterChain api(HttpSecurity http) throws Exception {
        return http
                .csrf(csrf -> csrf.disable())
                .cors(Customizer.withDefaults())
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers(HttpMethod.POST,
                                "/auth/register", "/auth/verify", "/auth/verify/resend", "/auth/login",
                                "/auth/password-reset/request", "/auth/password-reset/confirm")
                        .permitAll()
                        .requestMatchers("/actuator/health", "/error", "/ws-chat/**").permitAll()
                        // HU-14: Stripe llama sin JWT; el controlador verifica la firma.
                        .requestMatchers(HttpMethod.POST, "/payments/stripe/webhook").permitAll()
                        // HU-09: las imágenes publicadas se ven sin sesión.
                        .requestMatchers(HttpMethod.GET, "/media/**").permitAll()
                        .anyRequest().authenticated())
                .oauth2ResourceServer(o -> o.jwt(Customizer.withDefaults()))
                // Cuenta autenticada en el MDC: logs, bitácora y auditoría de datos.
                .addFilterAfter(new AuthenticatedUserMdcFilter(), BearerTokenAuthenticationFilter.class)
                .build();
    }

    /** HU-01: hash BCrypt con costo 12. */
    @Bean
    PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder(12);
    }

    @Bean
    CorsConfigurationSource corsConfigurationSource(SruuProperties props) {
        final CorsConfiguration cors = new CorsConfiguration();
        cors.setAllowedOriginPatterns(props.cors().allowedOriginPatterns());
        cors.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        cors.setAllowedHeaders(List.of(
                "Authorization", "Content-Type", "Accept", RequestContext.REQUEST_ID_HEADER));
        cors.setExposedHeaders(List.of(RequestContext.REQUEST_ID_HEADER));
        cors.setMaxAge(3600L);
        final UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", cors);
        return source;
    }
}
