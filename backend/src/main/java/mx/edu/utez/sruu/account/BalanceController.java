package mx.edu.utez.sruu.account;

import java.util.UUID;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
class BalanceController {

    private final BalanceService service;

    BalanceController(BalanceService service) {
        this.service = service;
    }

    @GetMapping("/account/balance")
    BalanceResponse balance(@AuthenticationPrincipal Jwt jwt) {
        return service.balance(UUID.fromString(jwt.getSubject()));
    }
}
