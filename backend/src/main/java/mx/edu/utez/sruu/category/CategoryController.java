package mx.edu.utez.sruu.category;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.user.UserService;

@RestController
class CategoryController {

    record CategoryRequest(
            @NotBlank @Size(max = 40) String name,
            @Size(max = 60) String slug,
            @Size(max = 250) String description) {}

    record ActiveRequest(boolean active, @Size(max = 500) String reason) {}

    private final CategoryService service;
    private final UserService userService;

    CategoryController(CategoryService service, UserService userService) {
        this.service = service;
        this.userService = userService;
    }

    /** HU-34: categorías activas con conteo de artículos disponibles. */
    @GetMapping("/categories")
    List<CategoryResponse> catalog() {
        return service.forCatalog().stream().map(CategoryResponse::of).toList();
    }

    @GetMapping("/admin/categories")
    List<CategoryResponse> admin(@AuthenticationPrincipal Jwt jwt) {
        userService.requirePermission(subject(jwt), PermissionCodes.CATEGORY_MANAGE);
        return service.forAdmin().stream().map(CategoryResponse::of).toList();
    }

    @PostMapping("/admin/categories")
    @ResponseStatus(HttpStatus.CREATED)
    CategoryResponse create(
            @AuthenticationPrincipal Jwt jwt,
            @Valid @RequestBody CategoryRequest body) {
        return CategoryResponse.of(service.create(
                subject(jwt), body.name(), body.slug(), body.description()));
    }

    @PatchMapping("/admin/categories/{id}")
    CategoryResponse update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CategoryRequest body) {
        return CategoryResponse.of(service.update(
                subject(jwt), id, body.name(), body.slug(), body.description()));
    }

    @PatchMapping("/admin/categories/{id}/active")
    CategoryResponse setActive(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ActiveRequest body) {
        return CategoryResponse.of(service.setActive(
                subject(jwt), id, body.active(), body.reason()));
    }

    /** Baja lógica: no elimina la categoría ni sus publicaciones (HU-48). */
    @DeleteMapping("/admin/categories/{id}")
    CategoryResponse deactivate(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(defaultValue = "Baja lógica solicitada") String reason) {
        userService.requirePermission(subject(jwt), PermissionCodes.CATEGORY_MANAGE);
        return CategoryResponse.of(service.setActive(subject(jwt), id, false, reason));
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
