package mx.edu.utez.sruu.review;

import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;

public interface ReviewReplyRepository extends JpaRepository<ReviewReply, UUID> {

    Optional<ReviewReply> findByReviewId(UUID reviewId);

    boolean existsByReviewId(UUID reviewId);
}
