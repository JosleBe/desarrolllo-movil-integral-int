package mx.edu.utez.sruu.config;

import java.security.Principal;

import org.springframework.context.annotation.Configuration;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServletServerHttpRequest;
import org.springframework.messaging.simp.config.MessageBrokerRegistry;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.config.annotation.EnableWebSocketMessageBroker;
import org.springframework.web.socket.config.annotation.StompEndpointRegistry;
import org.springframework.web.socket.config.annotation.WebSocketMessageBrokerConfigurer;
import org.springframework.web.socket.server.HandshakeInterceptor;

import jakarta.servlet.http.HttpServletRequest;

/** STOMP sobre WebSocket para el chat en tiempo real (HU-42). */
@Configuration
@EnableWebSocketMessageBroker
class WebSocketConfig implements WebSocketMessageBrokerConfigurer {

    private final JwtDecoder jwtDecoder;

    WebSocketConfig(JwtDecoder jwtDecoder) {
        this.jwtDecoder = jwtDecoder;
    }

    @Override
    public void registerStompEndpoints(StompEndpointRegistry registry) {
        registry.addEndpoint("/ws-chat")
                .addInterceptors(new JwtHandshakeInterceptor(jwtDecoder))
                .setAllowedOriginPatterns("*");
    }

    @Override
    public void configureMessageBroker(MessageBrokerRegistry registry) {
        registry.setApplicationDestinationPrefixes("/app");
        registry.enableSimpleBroker("/topic");
    }

    /** Valida el JWT del handshake y lo expone como Principal de STOMP. */
    static class JwtHandshakeInterceptor implements HandshakeInterceptor {

        private final JwtDecoder jwtDecoder;

        JwtHandshakeInterceptor(JwtDecoder jwtDecoder) {
            this.jwtDecoder = jwtDecoder;
        }

        @Override
        public boolean beforeHandshake(
                ServerHttpRequest request,
                org.springframework.http.server.ServerHttpResponse response,
                WebSocketHandler wsHandler,
                java.util.Map<String, Object> attributes) {
            if (!(request instanceof ServletServerHttpRequest servletRequest)) {
                return false;
            }
            final HttpServletRequest http = servletRequest.getServletRequest();
            String token = http.getParameter("token");
            if (token == null || token.isBlank()) {
                final String header = http.getHeader("Authorization");
                token = header != null && header.startsWith("Bearer ")
                        ? header.substring(7)
                        : null;
            }
            if (token == null || token.isBlank()) {
                return false;
            }
            try {
                final Jwt jwt = jwtDecoder.decode(token);
                final Principal principal = () -> jwt.getSubject();
                attributes.put(Principal.class.getName(), principal);
                return true;
            } catch (RuntimeException ex) {
                return false;
            }
        }

        @Override
        public void afterHandshake(
                ServerHttpRequest request,
                org.springframework.http.server.ServerHttpResponse response,
                WebSocketHandler wsHandler,
                Exception exception) {}
    }
}
