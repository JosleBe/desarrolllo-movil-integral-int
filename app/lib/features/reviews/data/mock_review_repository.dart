import '../../rentals/domain/rental.dart';
import '../domain/review.dart';
import '../domain/review_repository.dart';

class MockReviewRepository implements ReviewRepository {
  MockReviewRepository() {
    _seed();
  }

  final Map<String, Review> _reviews = {};
  int _idCounter = 0;

  void _seed() {
    final now = DateTime.now();
    _reviews['rev-seed-1'] = Review(
      id: 'rev-seed-1',
      rentalId: 'r-seed-1',
      listingId: 'l-1',
      listingTitle: 'Bata de laboratorio',
      sellerId: 'u-laura',
      sellerName: 'Laura M.',
      reviewerId: 'u-maria',
      reviewerName: 'María G.',
      rating: 5,
      comment: 'La bata estaba impecable y la entrega fue muy puntual.',
      createdAt: now.subtract(const Duration(days: 12)),
    );
    _reviews['rev-seed-2'] = Review(
      id: 'rev-seed-2',
      rentalId: 'r-seed-2',
      listingId: 'l-3',
      listingTitle: 'Multímetro digital',
      sellerId: 'u-pedro',
      sellerName: 'Pedro S.',
      reviewerId: 'u-carlos',
      reviewerName: 'Carlos R.',
      rating: 4,
      comment: 'Funcionó bien, aunque faltaba un cable en el estuche.',
      createdAt: now.subtract(const Duration(days: 8)),
    );
    _reviews['rev-seed-3'] = Review(
      id: 'rev-seed-3',
      rentalId: 'r-seed-3',
      listingId: 'l-0',
      listingTitle: 'Calculadora científica Casio fx-991',
      sellerId: 'u-demo',
      sellerName: 'Usuario Demo',
      reviewerId: 'u-carlos',
      reviewerName: 'Carlos R.',
      rating: 5,
      comment: 'Todo excelente, volvería a rentar con él.',
      createdAt: now.subtract(const Duration(days: 4)),
    );
  }

  String _nextId() => 'rev-${_idCounter++}';

  @override
  Future<Review> create({
    required Rental rental,
    required String reviewerId,
    required String reviewerName,
    required int rating,
    required String comment,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!canReviewRental(rental, reviewerId)) {
      throw const ReviewNotAllowed(
        'Solo el Rentador puede reseñar una renta finalizada',
      );
    }
    if (rating < 1 || rating > 5) {
      throw const InvalidReview('La calificación debe estar entre 1 y 5');
    }
    if (_reviews.values.any((review) => review.rentalId == rental.id)) {
      throw const DuplicateReview();
    }
    final review = Review(
      id: _nextId(),
      rentalId: rental.id,
      listingId: rental.listingId,
      listingTitle: rental.listingTitle,
      sellerId: rental.ownerId,
      sellerName: rental.ownerName,
      reviewerId: reviewerId,
      reviewerName: reviewerName,
      rating: rating,
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );
    _reviews[review.id] = review;
    return review;
  }

  @override
  Future<List<Review>> listForSeller(String sellerId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _reviews.values
        .where((review) => review.sellerId == sellerId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<List<Review>> listForListing(String listingId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _reviews.values
        .where((review) => review.listingId == listingId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<Review?> findByRental(String rentalId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    for (final review in _reviews.values) {
      if (review.rentalId == rentalId) return review;
    }
    return null;
  }

  @override
  Future<Review?> findById(String reviewId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return _reviews[reviewId];
  }

  @override
  Future<Review> reply({
    required String reviewId,
    required String sellerId,
    required String reply,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final review = _reviews[reviewId];
    if (review == null) {
      throw const InvalidReview('No existe esa reseña');
    }
    if (review.sellerId != sellerId) {
      throw const ReviewNotAllowed(
        'Solo el Vendedor puede responder esta reseña',
      );
    }
    if (review.hasReply) {
      throw const DuplicateReview('Ya existe una respuesta para esta reseña');
    }
    final trimmed = reply.trim();
    if (trimmed.isEmpty) {
      throw const InvalidReview('Escribe una respuesta');
    }
    final updated = review.copyWith(
      sellerReply: trimmed,
      sellerRepliedAt: DateTime.now(),
    );
    _reviews[reviewId] = updated;
    return updated;
  }
}
