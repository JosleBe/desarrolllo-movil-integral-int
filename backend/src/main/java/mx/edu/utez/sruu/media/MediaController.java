package mx.edu.utez.sruu.media;

import java.io.IOException;
import java.util.Set;
import java.util.UUID;

import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;

import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.user.UserService;

/**
 * HU-09: el Vendedor sube cada foto; la API la optimiza y la guarda en el
 * almacenamiento configurado. La publicación referencia la URL devuelta.
 */
@RestController
class MediaController {

    record UploadResponse(String url, String key, int width, int height, long bytes) {}

    private static final Set<String> ACCEPTED = Set.of(
            MediaType.IMAGE_JPEG_VALUE, MediaType.IMAGE_PNG_VALUE);

    private final ImageOptimizer optimizer;
    private final ImageStorage storage;
    private final UserService users;

    MediaController(ImageOptimizer optimizer, ImageStorage storage, UserService users) {
        this.optimizer = optimizer;
        this.storage = storage;
        this.users = users;
    }

    @PostMapping("/uploads/images")
    @ResponseStatus(HttpStatus.CREATED)
    UploadResponse upload(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam("file") MultipartFile file) throws IOException {
        users.requireSeller(UUID.fromString(jwt.getSubject()));
        if (file.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_IMAGE", "Elige una foto.");
        }
        if (file.getContentType() != null && !ACCEPTED.contains(file.getContentType())
                && !file.getContentType().equals(MediaType.APPLICATION_OCTET_STREAM_VALUE)) {
            throw new ApiException(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "UNSUPPORTED_IMAGE",
                    "Sube la foto en formato JPEG o PNG.");
        }
        final ImageOptimizer.Optimized optimized = optimizer.optimize(file.getBytes());
        final String key = UUID.randomUUID() + ".jpg";
        final String url = storage.store(key, optimized.bytes(), MediaType.IMAGE_JPEG_VALUE);
        return new UploadResponse(
                url != null ? url : ServletUriComponentsBuilder.fromCurrentContextPath()
                        .path("/media/").path(key).toUriString(),
                key, optimized.width(), optimized.height(), optimized.bytes().length);
    }

    @GetMapping("/media/{key}")
    ResponseEntity<byte[]> media(@PathVariable String key) {
        final byte[] bytes;
        try {
            bytes = storage.load(key).orElse(null);
        } catch (IllegalArgumentException e) {
            return ResponseEntity.notFound().build();
        }
        if (bytes == null) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok()
                .contentType(MediaType.IMAGE_JPEG)
                .cacheControl(CacheControl.maxAge(java.time.Duration.ofDays(365)).cachePublic())
                .body(bytes);
    }
}
