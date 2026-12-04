package mx.edu.utez.sruu.logging;

import java.io.IOException;
import java.util.UUID;
import java.util.regex.Pattern;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Primer filtro de cada petición: asigna el {@code requestId} (lo devuelve en
 * {@code X-Request-Id}), deja IP y agente en el MDC y escribe una línea de
 * acceso con método, ruta, estado y duración. No registra la query string ni
 * cuerpos: pueden traer códigos o datos personales.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class RequestLoggingFilter extends OncePerRequestFilter {

    private static final Logger access = LoggerFactory.getLogger("sruu.http");
    private static final Pattern SAFE_ID = Pattern.compile("[A-Za-z0-9._-]{8,64}");

    @Override
    protected void doFilterInternal(
            HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        final long start = System.nanoTime();
        final String requestId = requestId(request);
        MDC.put(RequestContext.REQUEST_ID, requestId);
        MDC.put(RequestContext.CLIENT_IP, request.getRemoteAddr());
        final String agent = request.getHeader("User-Agent");
        if (agent != null) {
            MDC.put(RequestContext.USER_AGENT, agent.length() > 300 ? agent.substring(0, 300) : agent);
        }
        response.setHeader(RequestContext.REQUEST_ID_HEADER, requestId);
        boolean failed = false;
        try {
            chain.doFilter(request, response);
        } catch (IOException | ServletException | RuntimeException e) {
            failed = true;
            access.error("Error no controlado en {} {}", request.getMethod(), request.getRequestURI(), e);
            throw e;
        } finally {
            if (!isQuiet(request)) {
                final long ms = (System.nanoTime() - start) / 1_000_000;
                final int status = failed ? 500 : response.getStatus();
                if (status >= 500) {
                    access.warn("{} {} -> {} ({} ms)", request.getMethod(), request.getRequestURI(), status, ms);
                } else {
                    access.info("{} {} -> {} ({} ms)", request.getMethod(), request.getRequestURI(), status, ms);
                }
            }
            MDC.remove(RequestContext.REQUEST_ID);
            MDC.remove(RequestContext.USER_ID);
            MDC.remove(RequestContext.CLIENT_IP);
            MDC.remove(RequestContext.USER_AGENT);
        }
    }

    /** El healthcheck de Docker pega cada pocos segundos: no ensucia el log. */
    private static boolean isQuiet(HttpServletRequest request) {
        return request.getRequestURI().endsWith("/actuator/health");
    }

    private static String requestId(HttpServletRequest request) {
        final String incoming = request.getHeader(RequestContext.REQUEST_ID_HEADER);
        return incoming != null && SAFE_ID.matcher(incoming).matches()
                ? incoming
                : UUID.randomUUID().toString();
    }
}
