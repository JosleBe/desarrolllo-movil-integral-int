package mx.edu.utez.sruu.support;

import org.springframework.jdbc.core.JdbcTemplate;

/** Deja exactamente los roles indicados a la cuenta (tabla user_roles, V10). */
public final class TestRoles {

    private TestRoles() {}

    public static void set(JdbcTemplate jdbc, String email,
            boolean renter, boolean seller, boolean reception, boolean admin) {
        jdbc.update("delete from user_roles where user_id = (select id from users where email = ?)", email);
        grantIf(jdbc, email, "RENTADOR", renter);
        grantIf(jdbc, email, "VENDEDOR", seller);
        grantIf(jdbc, email, "RECEPCION", reception);
        grantIf(jdbc, email, "ADMIN", admin);
    }

    /** Agrega un rol sin tocar los demás. */
    public static void grant(JdbcTemplate jdbc, String email, String roleCode) {
        jdbc.update("insert into user_roles (user_id, role_id) "
                + "select u.id, r.id from users u, roles r where u.email = ? and r.code = ? "
                + "on conflict do nothing", email, roleCode);
    }

    private static void grantIf(JdbcTemplate jdbc, String email, String roleCode, boolean grant) {
        if (grant) {
            grant(jdbc, email, roleCode);
        }
    }
}
