package mx.edu.utez.sruu.media;

import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.Iterator;

import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.stream.MemoryCacheImageOutputStream;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import mx.edu.utez.sruu.common.ApiException;

/**
 * HU-09 / RNF-06: optimiza cada foto antes de guardarla. Reduce el lado mayor
 * a {@value #MAX_SIDE} px y la recomprime como JPEG; además descarta los
 * metadatos (EXIF con ubicación) al volver a codificar.
 */
@Component
public class ImageOptimizer {

    static final int MAX_SIDE = 1600;
    static final float QUALITY = 0.82f;

    public record Optimized(byte[] bytes, int width, int height) {}

    public Optimized optimize(byte[] original) {
        final BufferedImage source;
        try {
            source = ImageIO.read(new ByteArrayInputStream(original));
        } catch (IOException e) {
            throw invalid();
        }
        if (source == null) {
            throw invalid();
        }
        final double scale = Math.min(1.0,
                (double) MAX_SIDE / Math.max(source.getWidth(), source.getHeight()));
        final int width = Math.max(1, (int) Math.round(source.getWidth() * scale));
        final int height = Math.max(1, (int) Math.round(source.getHeight() * scale));

        // JPEG no admite transparencia: se pinta sobre fondo blanco.
        final BufferedImage target = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        final Graphics2D g = target.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION,
                RenderingHints.VALUE_INTERPOLATION_BICUBIC);
        g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
        g.setColor(java.awt.Color.WHITE);
        g.fillRect(0, 0, width, height);
        g.drawImage(source, 0, 0, width, height, null);
        g.dispose();

        return new Optimized(encodeJpeg(target), width, height);
    }

    private static byte[] encodeJpeg(BufferedImage image) {
        final Iterator<ImageWriter> writers = ImageIO.getImageWritersByFormatName("jpeg");
        if (!writers.hasNext()) {
            throw new IllegalStateException("No hay codificador JPEG disponible");
        }
        final ImageWriter writer = writers.next();
        final ImageWriteParam params = writer.getDefaultWriteParam();
        params.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
        params.setCompressionQuality(QUALITY);
        final ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (MemoryCacheImageOutputStream stream = new MemoryCacheImageOutputStream(out)) {
            writer.setOutput(stream);
            writer.write(null, new IIOImage(image, null, null), params);
        } catch (IOException e) {
            throw new IllegalStateException("No se pudo comprimir la imagen", e);
        } finally {
            writer.dispose();
        }
        return out.toByteArray();
    }

    private static ApiException invalid() {
        return new ApiException(HttpStatus.BAD_REQUEST, "INVALID_IMAGE",
                "El archivo no es una imagen JPEG o PNG válida.");
    }
}
