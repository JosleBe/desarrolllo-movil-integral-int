package mx.edu.utez.sruu.admin;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.user.UserService;

@Service
public class MetricsService {

    private static final List<String> PAID_STATUSES = List.of(
            "PAID", "CONFIRMED", "IN_RECEPTION", "DELIVERED", "ON_RENT", "RETURNED", "COMPLETED");

    private final JdbcTemplate jdbc;
    private final UserService userService;

    public MetricsService(JdbcTemplate jdbc, UserService userService) {
        this.jdbc = jdbc;
        this.userService = userService;
    }

    @Transactional(readOnly = true)
    public MetricsResponse metrics(UUID adminId, String from, String to) {
        userService.requirePermission(adminId, PermissionCodes.METRICS_READ);
        final Instant start = parseDate(from, true);
        final Instant end = parseDate(to, false);
        if (start != null && end != null && !start.isBefore(end)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_DATE_RANGE",
                    "La fecha inicial debe ser anterior a la final.");
        }
        final StringBuilder filter = new StringBuilder();
        final List<Object> args = new ArrayList<>();
        if (start != null) {
            filter.append(" and created_at >= ?");
            args.add(java.sql.Timestamp.from(start));
        }
        if (end != null) {
            filter.append(" and created_at < ?");
            args.add(java.sql.Timestamp.from(end));
        }
        final Object[] params = args.toArray();
        final String where = filter.toString();
        final long users = count("select count(*) from users where true" + where, params);
        final long rentals = count("select count(*) from rentals where true" + where, params);
        final long incidents = count("select count(*) from incidents where true" + where, params);
        final BigDecimal income = jdbc.queryForObject(
                "select coalesce(sum(payment_amount), 0) from rentals where status in ("
                        + placeholders(PAID_STATUSES.size()) + ")" + where,
                BigDecimal.class,
                paidParams(params));
        final List<MetricsResponse.Trend> trend = jdbc.query(
                "select to_char(created_at at time zone 'UTC', 'YYYY-MM-DD') as day, "
                        + "count(*) as rentals, "
                        + "coalesce(sum(case when status in ("
                        + placeholders(PAID_STATUSES.size())
                        + ") then payment_amount else 0 end), 0) as income "
                        + "from rentals where true" + where
                        + " group by day order by day",
                (rs, rowNum) -> new MetricsResponse.Trend(
                        rs.getString("day"),
                        rs.getLong("rentals"),
                        rs.getBigDecimal("income")),
                paidParams(params));
        return MetricsResponse.of(users, rentals, incidents, income, trend);
    }

    private Object[] paidParams(Object[] dateParams) {
        final List<Object> all = new ArrayList<>(PAID_STATUSES);
        all.addAll(java.util.Arrays.asList(dateParams));
        return all.toArray();
    }

    private static String placeholders(int count) {
        return String.join(", ", java.util.Collections.nCopies(count, "?"));
    }

    private long count(String sql, Object[] params) {
        final Long value = jdbc.queryForObject(sql, Long.class, params);
        return value == null ? 0L : value;
    }

    private static Instant parseDate(String value, boolean startOfDay) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            final LocalDate date = LocalDate.parse(value.trim());
            return startOfDay
                    ? date.atStartOfDay(ZoneOffset.UTC).toInstant()
                    : date.plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant();
        } catch (DateTimeParseException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_DATE",
                    "Las fechas deben tener el formato yyyy-MM-dd.");
        }
    }

    public record MetricsResponse(
            long users,
            long rentals,
            long incidents,
            BigDecimal income,
            List<Trend> trend) {

        public record Trend(String date, long rentals, BigDecimal income) {}

        static MetricsResponse of(
                long users,
                long rentals,
                long incidents,
                BigDecimal income,
                List<Trend> trend) {
            return new MetricsResponse(users, rentals, incidents, income, trend);
        }
    }
}
