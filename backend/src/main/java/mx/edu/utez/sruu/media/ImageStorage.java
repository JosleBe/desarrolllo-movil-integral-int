package mx.edu.utez.sruu.media;

import java.util.Optional;

/** Destino de las imágenes de las publicaciones (HU-09, RNF-06). */
public interface ImageStorage {

    /**
     * Guarda la imagen y devuelve su URL pública, o {@code null} si la sirve
     * la propia API en {@code /media/{key}}.
     */
    String store(String key, byte[] bytes, String contentType);

    /** Contenido de una imagen servida por la API; vacío si no existe. */
    Optional<byte[]> load(String key);
}
