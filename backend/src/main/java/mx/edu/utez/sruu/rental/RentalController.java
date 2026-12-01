package mx.edu.utez.sruu.rental;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import mx.edu.utez.sruu.common.Dates;
import mx.edu.utez.sruu.listing.RentalPeriod;
import mx.edu.utez.sruu.reception.ReceptionService;

/** Rentas del Rentador y del Vendedor (HU-12 a HU-16, HU-36 a HU-40). */
@RestController
class RentalController {

    record CreateRequest(
            @NotNull UUID listingId,
            @NotNull RentalPeriod period,
            @NotBlank String startAt,
            @NotBlank String endAt) {}

    record RejectRequest(@Size(max = 500) String reason) {}

    record ReturnRequest(@NotBlank String returnedAt, @Size(max = 500) String condition) {}

    record CancelRequest(@NotBlank @Size(max = 500) String reason) {}

    record PayRequest(@NotNull Boolean useBalance, Boolean simulateFailure) {}

    private final RentalService service;
    private final ReceptionService reception;
    private final boolean allowSimulatedFailure;

    RentalController(
            RentalService service,
            ReceptionService reception,
            PaymentsProperties payments) {
        this.service = service;
        this.reception = reception;
        this.allowSimulatedFailure = payments.allowSimulatedFailure();
    }

    @PostMapping("/rentals")
    @ResponseStatus(HttpStatus.CREATED)
    RentalResponse create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateRequest body) {
        return service.request(subject(jwt), body.listingId(), body.period(),
                Dates.parse(body.startAt()), Dates.parse(body.endAt()));
    }

    @GetMapping("/admin/rentals")
    List<RentalResponse> all(@AuthenticationPrincipal Jwt jwt) {
        return service.all(subject(jwt));
    }

    @GetMapping("/rentals/mine")
    List<RentalResponse> mine(@AuthenticationPrincipal Jwt jwt) {
        return service.mine(subject(jwt));
    }

    @GetMapping("/rentals/received")
    List<RentalResponse> received(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) Rental.Status status) {
        return service.received(subject(jwt), status);
    }

    @GetMapping("/rentals/payments")
    List<RentalResponse> payments(@AuthenticationPrincipal Jwt jwt) {
        return service.payments(subject(jwt));
    }

    @GetMapping("/rentals/earnings")
    EarningsResponse earnings(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = "ALL") EarningsResponse.Period period,
            @RequestParam(required = false) UUID listingId) {
        return service.earnings(subject(jwt), period, listingId);
    }

    @PostMapping("/rentals/{id}/approve")
    RentalResponse approve(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.approve(subject(jwt), id);
    }

    @PostMapping("/rentals/{id}/reject")
    RentalResponse reject(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody(required = false) RejectRequest body) {
        return service.reject(subject(jwt), id, body == null ? null : body.reason());
    }

    @PostMapping("/rentals/{id}/cancel")
    RentalResponse cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.cancel(subject(jwt), id);
    }

    /** HU-21: la devolución la registra Recepción. */
    @PostMapping("/rentals/{id}/return")
    ReturnResponse returnRental(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ReturnRequest body) {
        return reception.registerReturn(subject(jwt), id, null, body.condition(),
                Dates.parse(body.returnedAt()));
    }

    @PostMapping("/rentals/{id}/cancel-by-seller")
    CancelResponse cancelBySeller(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CancelRequest body) {
        return service.cancelBySeller(subject(jwt), id, body.reason());
    }

    @PostMapping("/rentals/{id}/pay")
    PayResponse pay(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody PayRequest body) {
        return service.pay(subject(jwt), id, Boolean.TRUE.equals(body.useBalance()),
                allowSimulatedFailure && Boolean.TRUE.equals(body.simulateFailure()));
    }

    record CheckoutRequest(@NotNull Boolean useBalance) {}

    /** HU-14: inicia el pago; con Stripe devuelve el clientSecret de la tarjeta. */
    @PostMapping("/rentals/{id}/checkout")
    CheckoutResponse checkout(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CheckoutRequest body) {
        return service.checkout(subject(jwt), id, Boolean.TRUE.equals(body.useBalance()));
    }

    @GetMapping("/rentals/{id}/ticket")
    TicketResponse ticket(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.ticket(subject(jwt), id);
    }

    @GetMapping("/rentals/{id}")
    RentalResponse detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.detail(subject(jwt), id);
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
