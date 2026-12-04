package mx.edu.utez.sruu.logging;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;

import javax.sql.DataSource;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.jdbc.datasource.DelegatingDataSource;

/**
 * Al tomar una conexión del pool le copia la cuenta y la petición en curso
 * ({@code sruu.actor_id}, {@code sruu.request_id}). Los triggers de
 * {@code audit_data_change} las leen con {@code current_setting}. Se
 * sobrescriben en cada préstamo, así que una conexión reutilizada nunca
 * arrastra el usuario de otra petición.
 */
public class AuditContextDataSource extends DelegatingDataSource {

    private static final Logger log = LoggerFactory.getLogger(AuditContextDataSource.class);
    private static final String SQL =
            "select set_config('sruu.actor_id', ?, false), set_config('sruu.request_id', ?, false)";

    public AuditContextDataSource(DataSource target) {
        super(target);
    }

    @Override
    public Connection getConnection() throws SQLException {
        return withContext(super.getConnection());
    }

    @Override
    public Connection getConnection(String username, String password) throws SQLException {
        return withContext(super.getConnection(username, password));
    }

    private static Connection withContext(Connection connection) {
        try (PreparedStatement ps = connection.prepareStatement(SQL)) {
            ps.setString(1, orEmpty(MDC.get(RequestContext.USER_ID)));
            ps.setString(2, orEmpty(MDC.get(RequestContext.REQUEST_ID)));
            ps.execute();
        } catch (SQLException e) {
            // La auditoría de datos no debe tumbar la petición.
            log.warn("No se pudo propagar el contexto de auditoría a la conexión: {}", e.getMessage());
        }
        return connection;
    }

    private static String orEmpty(String value) {
        return value == null ? "" : value;
    }
}
