package mx.edu.utez.sruu.unitarias;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.Duration;
import java.time.Instant;

import org.junit.jupiter.api.Test;

import mx.edu.utez.sruu.listing.RentalPeriod;

/** HU-08 / HU-13: unidades cobrables por periodo de renta. */
class RentalPeriodTest {

    private static final Instant START = Instant.parse("2026-11-03T08:00:00Z");

    @Test
    void redondeaHaciaArribaConMinimoUno() {
        assertThat(RentalPeriod.HOUR.units(START, START.plus(Duration.ofMinutes(90)))).isEqualTo(2);
        assertThat(RentalPeriod.DAY.units(START, START.plus(Duration.ofHours(24)))).isEqualTo(1);
        assertThat(RentalPeriod.DAY.units(START, START.plus(Duration.ofHours(25)))).isEqualTo(2);
        assertThat(RentalPeriod.WEEK.units(START, START.plus(Duration.ofDays(8)))).isEqualTo(2);
        assertThat(RentalPeriod.DAY.units(START, START)).isEqualTo(1);
    }

    @Test
    void interpretaNombresEnEspanolEIngles() {
        assertThat(RentalPeriod.parse("día")).isEqualTo(RentalPeriod.DAY);
        assertThat(RentalPeriod.parse("POR SEMANA")).isEqualTo(RentalPeriod.WEEK);
        assertThat(RentalPeriod.parse("hour")).isEqualTo(RentalPeriod.HOUR);
        assertThat(RentalPeriod.parse(" ")).isNull();
        assertThatThrownBy(() -> RentalPeriod.parse("mes"))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
