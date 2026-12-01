package mx.edu.utez.sruu.media;

import java.net.URI;
import java.util.Optional;

import software.amazon.awssdk.auth.credentials.AwsBasicCredentials;
import software.amazon.awssdk.auth.credentials.StaticCredentialsProvider;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.BucketAlreadyOwnedByYouException;
import software.amazon.awssdk.services.s3.model.CreateBucketRequest;
import software.amazon.awssdk.services.s3.model.HeadBucketRequest;
import software.amazon.awssdk.services.s3.model.NoSuchBucketException;
import software.amazon.awssdk.services.s3.model.PutBucketPolicyRequest;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;

import mx.edu.utez.sruu.config.SruuProperties;

/**
 * Almacenamiento compatible con S3 (MinIO en Docker; un bucket en la nube en
 * producción). Las imágenes se leen públicamente; solo la API escribe.
 */
public class S3ImageStorage implements ImageStorage {

    private final S3Client client;
    private final String bucket;
    private final String publicUrl;

    public S3ImageStorage(SruuProperties.Storage.S3 config) {
        this.client = S3Client.builder()
                .endpointOverride(URI.create(config.endpoint()))
                .region(Region.of(config.region()))
                .forcePathStyle(true)
                .credentialsProvider(StaticCredentialsProvider.create(
                        AwsBasicCredentials.create(config.accessKey(), config.secretKey())))
                .build();
        this.bucket = config.bucket();
        this.publicUrl = config.publicUrl().replaceAll("/+$", "");
        ensureBucket();
    }

    private void ensureBucket() {
        try {
            client.headBucket(HeadBucketRequest.builder().bucket(bucket).build());
        } catch (NoSuchBucketException e) {
            try {
                client.createBucket(CreateBucketRequest.builder().bucket(bucket).build());
            } catch (BucketAlreadyOwnedByYouException ignored) {
                // Otro nodo lo creó al mismo tiempo.
            }
        }
        final String policy = """
                {"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":"*",
                "Action":["s3:GetObject"],"Resource":["arn:aws:s3:::%s/*"]}]}"""
                .formatted(bucket);
        client.putBucketPolicy(PutBucketPolicyRequest.builder()
                .bucket(bucket).policy(policy).build());
    }

    @Override
    public String store(String key, byte[] bytes, String contentType) {
        client.putObject(PutObjectRequest.builder()
                        .bucket(bucket).key(key).contentType(contentType)
                        .cacheControl("public, max-age=31536000, immutable")
                        .build(),
                RequestBody.fromBytes(bytes));
        return publicUrl + "/" + bucket + "/" + key;
    }

    @Override
    public Optional<byte[]> load(String key) {
        return Optional.empty();
    }
}
