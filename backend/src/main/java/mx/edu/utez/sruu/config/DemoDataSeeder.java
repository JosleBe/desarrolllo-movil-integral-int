package mx.edu.utez.sruu.config;

import java.math.BigDecimal;
import java.time.Clock;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.listing.Listing;
import mx.edu.utez.sruu.listing.ListingRepository;
import mx.edu.utez.sruu.listing.RentalPeriod;
import mx.edu.utez.sruu.user.Role;
import mx.edu.utez.sruu.user.RoleCode;
import mx.edu.utez.sruu.user.RoleRepository;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserRepository;

/**
 * Solo desarrollo ({@code sruu.seed-demo=true}): deja listas, verificadas,
 * las mismas cuentas que trae el mock de la app ({@code MockAuthRepository}),
 * con sus claves y permisos. Si ya existen, restablece clave y permisos.
 */
@Component
@ConditionalOnProperty(name = "sruu.seed-demo", havingValue = "true")
class DemoDataSeeder implements ApplicationRunner {

    private record Demo(String email, String fullName, String password, String phone,
                        boolean renter, boolean seller, boolean reception, boolean admin) {}

    private static final Demo[] ACCOUNTS = {
        new Demo("demo@utez.edu.mx", "Usuario Demo", "demo1234", "7771234567", true, true, true, true),
        new Demo("laura@utez.edu.mx", "Laura M.", "laura1234", null, true, true, false, false),
        new Demo("pedro@utez.edu.mx", "Pedro S.", "pedro1234", null, false, true, false, false),
    };

    private static final Logger log = LoggerFactory.getLogger(DemoDataSeeder.class);

    private record DemoListing(String owner, String title, String description, String category,
                               String condition, Map<RentalPeriod, BigDecimal> prices,
                               String lateFee) {}

    /** Mismo catálogo de ejemplo que el mock de la app (MockListingRepository). */
    private static final List<DemoListing> LISTINGS = List.of(
        new DemoListing("demo@utez.edu.mx", "Calculadora científica Casio fx-991",
                "Calculadora científica en excelente estado, ideal para cálculo e ingeniería.",
                "Calculadora", "asNew",
                Map.of(RentalPeriod.DAY, new BigDecimal("25"), RentalPeriod.WEEK, new BigDecimal("120")),
                "25"),
        new DemoListing("laura@utez.edu.mx", "Estuche de dibujo técnico",
                "Juego completo de dibujo técnico: escuadras, compás y transportador.",
                "Estuche de dibujo", "good",
                Map.of(RentalPeriod.WEEK, new BigDecimal("80")), "20"),
        new DemoListing("laura@utez.edu.mx", "Laptop Dell para prácticas",
                "Laptop i5, 8GB RAM. Para prácticas y presentaciones.",
                "Laptop", "used",
                Map.of(RentalPeriod.DAY, new BigDecimal("150"), RentalPeriod.HOUR, new BigDecimal("30")),
                "50"),
        new DemoListing("pedro@utez.edu.mx", "Multímetro digital",
                "Multímetro para prácticas de electrónica y circuitos.",
                "Multímetro", "good",
                Map.of(RentalPeriod.DAY, new BigDecimal("40")), "25"));

    private final UserRepository users;
    private final RoleRepository roles;
    private final ListingRepository listings;
    private final PasswordEncoder encoder;
    private final Clock clock;

    DemoDataSeeder(
            UserRepository users,
            RoleRepository roles,
            ListingRepository listings,
            PasswordEncoder encoder,
            Clock clock) {
        this.users = users;
        this.roles = roles;
        this.listings = listings;
        this.encoder = encoder;
        this.clock = clock;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        for (final Demo demo : ACCOUNTS) {
            final User user = users.findByEmailIgnoreCase(demo.email()).orElseGet(() ->
                    User.pending(demo.email(), demo.fullName(), encoder.encode(demo.password()), clock.instant()));
            if (!encoder.matches(demo.password(), user.getPasswordHash())) {
                user.replacePasswordHash(encoder.encode(demo.password()));
            }
            if (!user.isVerified()) {
                user.markVerified(clock.instant());
            }
            user.updateContact(null, demo.phone());
            user.replaceRoles(rolesOf(demo), clock.instant());
            users.save(user);
            log.info("Cuenta demo lista: {} / {}", demo.email(), demo.password());
        }
        seedListings();
    }

    private List<Role> rolesOf(Demo demo) {
        final List<Role> granted = new ArrayList<>();
        if (demo.renter()) granted.add(role(RoleCode.RENTADOR));
        if (demo.seller()) granted.add(role(RoleCode.VENDEDOR));
        if (demo.reception()) granted.add(role(RoleCode.RECEPCION));
        if (demo.admin()) granted.add(role(RoleCode.ADMIN));
        return granted;
    }

    private Role role(RoleCode code) {
        return roles.findByCode(code).orElseThrow();
    }

    /** Solo si el catálogo está vacío: no duplica ni pisa publicaciones reales. */
    private void seedListings() {
        if (listings.count() > 0) {
            return;
        }
        for (final DemoListing demo : LISTINGS) {
            users.findByEmailIgnoreCase(demo.owner()).ifPresent(owner -> {
                final Listing listing = Listing.publish(owner, demo.title(), demo.description(),
                        demo.category(), null, demo.condition(), demo.prices(), List.of(),
                        clock.instant());
                listing.setLateFee(new BigDecimal(demo.lateFee()));
                listings.save(listing);
            });
        }
        log.info("Catálogo demo listo: {} publicaciones", LISTINGS.size());
    }
}
