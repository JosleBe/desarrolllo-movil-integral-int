class Review {
  const Review({
    required this.id,
    required this.rentalId,
    required this.listingId,
    required this.listingTitle,
    required this.sellerId,
    required this.sellerName,
    required this.reviewerId,
    required this.reviewerName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.sellerReply,
    this.sellerRepliedAt,
  });

  final String id;
  final String rentalId;
  final String listingId;
  final String listingTitle;
  final String sellerId;
  final String sellerName;
  final String reviewerId;
  final String reviewerName;
  final int rating;
  final String comment;
  final DateTime createdAt;
  final String? sellerReply;
  final DateTime? sellerRepliedAt;

  bool get hasReply => sellerReply != null && sellerReply!.isNotEmpty;

  Review copyWith({String? sellerReply, DateTime? sellerRepliedAt}) {
    return Review(
      id: id,
      rentalId: rentalId,
      listingId: listingId,
      listingTitle: listingTitle,
      sellerId: sellerId,
      sellerName: sellerName,
      reviewerId: reviewerId,
      reviewerName: reviewerName,
      rating: rating,
      comment: comment,
      createdAt: createdAt,
      sellerReply: sellerReply ?? this.sellerReply,
      sellerRepliedAt: sellerRepliedAt ?? this.sellerRepliedAt,
    );
  }

  @override
  bool operator ==(Object other) => other is Review && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class ReviewSummary {
  const ReviewSummary({required this.average, required this.count});

  final double average;
  final int count;

  bool get isEmpty => count == 0;

  static ReviewSummary fromReviews(Iterable<Review> reviews) {
    final list = reviews.toList(growable: false);
    if (list.isEmpty) return const ReviewSummary(average: 0, count: 0);
    final total = list.fold<int>(0, (sum, review) => sum + review.rating);
    return ReviewSummary(average: total / list.length, count: list.length);
  }
}
