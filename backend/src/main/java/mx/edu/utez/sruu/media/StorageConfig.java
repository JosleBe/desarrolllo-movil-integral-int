package mx.edu.utez.sruu.media;

import java.nio.file.Path;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import mx.edu.utez.sruu.config.SruuProperties;

@Configuration(proxyBeanMethods = false)
class StorageConfig {

    @Bean
    ImageStorage imageStorage(SruuProperties props) {
        final SruuProperties.Storage storage = props.storage();
        if (storage != null && "s3".equalsIgnoreCase(storage.type())) {
            return new S3ImageStorage(storage.s3());
        }
        final String dir = storage == null || storage.localDir() == null
                ? "./data/media" : storage.localDir();
        return new LocalImageStorage(Path.of(dir));
    }
}
