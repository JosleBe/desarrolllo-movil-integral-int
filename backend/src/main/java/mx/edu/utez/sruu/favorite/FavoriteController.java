package mx.edu.utez.sruu.favorite;

import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Favoritos del usuario autenticado (HU-32). */
@RestController
class FavoriteController {

    private final FavoriteService service;

    FavoriteController(FavoriteService service) {
        this.service = service;
    }

    @GetMapping("/favorites")
    List<UUID> list(@AuthenticationPrincipal Jwt jwt) {
        return service.list(subject(jwt));
    }

    @PostMapping("/favorites/{listingId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void add(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID listingId) {
        service.add(subject(jwt), listingId);
    }

    @DeleteMapping("/favorites/{listingId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void remove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID listingId) {
        service.remove(subject(jwt), listingId);
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
