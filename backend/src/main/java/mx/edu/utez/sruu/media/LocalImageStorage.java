package mx.edu.utez.sruu.media;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Optional;

/** Guarda en disco; útil en desarrollo y en las pruebas. */
public class LocalImageStorage implements ImageStorage {

    private final Path root;

    public LocalImageStorage(Path root) {
        this.root = root.toAbsolutePath().normalize();
        try {
            Files.createDirectories(this.root);
        } catch (IOException e) {
            throw new UncheckedIOException("No se pudo crear " + this.root, e);
        }
    }

    @Override
    public String store(String key, byte[] bytes, String contentType) {
        try {
            Files.write(resolve(key), bytes);
        } catch (IOException e) {
            throw new UncheckedIOException("No se pudo guardar la imagen", e);
        }
        return null;
    }

    @Override
    public Optional<byte[]> load(String key) {
        final Path file = resolve(key);
        if (!Files.isRegularFile(file)) {
            return Optional.empty();
        }
        try {
            return Optional.of(Files.readAllBytes(file));
        } catch (IOException e) {
            return Optional.empty();
        }
    }

    /** Impide salir del directorio con rutas como {@code ../}. */
    private Path resolve(String key) {
        final Path file = root.resolve(key).normalize();
        if (!file.startsWith(root) || !key.matches("[A-Za-z0-9-]+\\.jpg")) {
            throw new IllegalArgumentException("Clave de imagen inválida");
        }
        return file;
    }
}
