import '../domain/review.dart';
import '../domain/review_repository.dart';

class _ReviewableRental {
  const _ReviewableRental({
    required this.renterId,
    required this.sellerId,
    required this.completed,
  });

  final String renterId;
  final String sellerId;
  final bool completed;
}

class MockReviewRepository implements ReviewRepository {
  MockReviewRepository() {
    _seed();
  }

  final List<Review> _reviews = <Review>[];

  final Map<String, _ReviewableRental> _rentals = <String, _ReviewableRental>{};

  int _reviewCounter = 0;

  void _seed() {
    final now = DateTime.now();
    _rentals.addAll({
      'r-seed-1': const _ReviewableRental(
        renterId: 'u-carlos',
        sellerId: 'u-demo',
        completed: true,
      ),
      'r-seed-2': const _ReviewableRental(
        renterId: 'u-maria',
        sellerId: 'u-demo',
        completed: true,
      ),
      'r-seed-3': const _ReviewableRental(
        renterId: 'u-demo',
        sellerId: 'u-laura',
        completed: true,
      ),
      'r-seed-4': const _ReviewableRental(
        renterId: 'u-demo',
        sellerId: 'u-pedro',
        completed: true,
      ),
      'r-seed-5': const _ReviewableRental(
        renterId: 'u-demo',
        sellerId: 'u-laura',
        completed: false,
      ),
      'r-seed-6': const _ReviewableRental(
        renterId: 'u-maria',
        sellerId: 'u-demo',
        completed: true,
      ),
    });
    _reviews.addAll([
      Review(
        id: _nextId(),
        rentalId: 'r-seed-1',
        reviewerId: 'u-carlos',
        reviewerName: 'Carlos R.',
        sellerId: 'u-demo',
        rating: 5,
        comment: 'Artículo en excelente estado y entrega puntual.',
        createdAt: now.subtract(const Duration(days: 8)),
        reply: '¡Gracias por tu comentario!',
      ),
      Review(
        id: _nextId(),
        rentalId: 'r-seed-2',
        reviewerId: 'u-maria',
        reviewerName: 'María G.',
        sellerId: 'u-demo',
        rating: 4,
        comment: 'Todo correcto, repetiría la renta.',
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Review(
        id: _nextId(),
        rentalId: 'r-seed-3',
        reviewerId: 'u-demo',
        reviewerName: 'Usuario Demo',
        sellerId: 'u-laura',
        rating: 5,
        comment: 'Muy buena comunicación durante la renta.',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ]);
  }

  String _nextId() => 'rv-${_reviewCounter++}';

  @override
  Future<List<Review>> listForSeller(String sellerId) async {
    final items =
        _reviews.where((review) => review.sellerId == sellerId).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(items);
  }

  @override
  Future<List<Review>> listByReviewer(String reviewerId) async {
    final items =
        _reviews.where((review) => review.reviewerId == reviewerId).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(items);
  }

  @override
  Future<Reputation> reputationFor(String sellerId) async {
    final reviews = await listForSeller(sellerId);
    final completedIds = <String>{
      ..._rentals.entries
          .where(
            (entry) =>
                entry.value.sellerId == sellerId && entry.value.completed,
          )
          .map((entry) => entry.key),
      ...reviews.map((review) => review.rentalId),
    };
    if (reviews.isEmpty) {
      return Reputation(
        average: 0,
        completedRentals: completedIds.length,
        ratingCount: 0,
      );
    }
    final total = reviews.fold<int>(0, (sum, review) => sum + review.rating);
    final average = (total / reviews.length * 10).roundToDouble() / 10;
    return Reputation(
      average: average,
      completedRentals: completedIds.length,
      ratingCount: reviews.length,
    );
  }

  @override
  Future<bool> canReview({
    required String rentalId,
    required String reviewerId,
  }) async {
    if (reviewerId.isEmpty ||
        _reviews.any((review) => review.rentalId == rentalId)) {
      return false;
    }
    final rental = _rentals[rentalId];
    if (rental == null) return true;
    return rental.completed && rental.renterId == reviewerId;
  }

  @override
  Future<Review> submit({
    required String rentalId,
    required String sellerId,
    required String reviewerId,
    required String reviewerName,
    required int rating,
    required String comment,
  }) async {
    if (rating < 1 || rating > 5) throw const InvalidReviewRating();
    if (comment.trim().isEmpty) throw const InvalidReviewComment();
    if (_reviews.any((review) => review.rentalId == rentalId)) {
      throw const AlreadyReviewed();
    }
    final rental = _rentals[rentalId];
    if (rental != null &&
        (!rental.completed ||
            rental.renterId != reviewerId ||
            rental.sellerId != sellerId)) {
      throw const RentalNotReviewable();
    }

    final review = Review(
      id: _nextId(),
      rentalId: rentalId,
      reviewerId: reviewerId,
      reviewerName: reviewerName.trim().isEmpty
          ? 'Usuario'
          : reviewerName.trim(),
      sellerId: sellerId,
      rating: rating,
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );
    _reviews.add(review);
    return review;
  }

  @override
  Future<Review> reply({
    required String reviewId,
    required String reply,
  }) async {
    if (reply.trim().isEmpty) throw const InvalidReviewComment();
    final index = _reviews.indexWhere((review) => review.id == reviewId);
    if (index < 0) throw const RentalNotReviewable();
    final current = _reviews[index];
    if (current.hasReply) throw const AlreadyReplied();
    final updated = current.copyWith(reply: reply.trim());
    _reviews[index] = updated;
    return updated;
  }
}
