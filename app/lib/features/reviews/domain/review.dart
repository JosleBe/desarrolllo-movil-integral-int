class Review {
  const Review({
    required this.id,
    required this.rentalId,
    required this.reviewerId,
    required this.reviewerName,
    required this.sellerId,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.reply,
  });

  final String id;
  final String rentalId;
  final String reviewerId;
  final String reviewerName;
  final String sellerId;
  final int rating;
  final String comment;
  final DateTime createdAt;
  final String? reply;

  bool get hasReply => reply != null && reply!.trim().isNotEmpty;

  Review copyWith({String? reply}) => Review(
    id: id,
    rentalId: rentalId,
    reviewerId: reviewerId,
    reviewerName: reviewerName,
    sellerId: sellerId,
    rating: rating,
    comment: comment,
    createdAt: createdAt,
    reply: reply ?? this.reply,
  );

  @override
  bool operator ==(Object other) => other is Review && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class Reputation {
  const Reputation({
    required this.average,
    required this.completedRentals,
    required this.ratingCount,
  });

  final double average;
  final int completedRentals;
  final int ratingCount;

  Reputation copyWith({
    double? average,
    int? completedRentals,
    int? ratingCount,
  }) {
    return Reputation(
      average: average ?? this.average,
      completedRentals: completedRentals ?? this.completedRentals,
      ratingCount: ratingCount ?? this.ratingCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Reputation &&
      other.average == average &&
      other.completedRentals == completedRentals &&
      other.ratingCount == ratingCount;

  @override
  int get hashCode => Object.hash(average, completedRentals, ratingCount);
}
