import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../rentals/presentation/providers/rentals_providers.dart';
import '../../domain/reputation.dart';
import 'review_providers.dart';

final userReputationProvider = FutureProvider.family<UserReputation, String>((
  ref,
  userId,
) async {
  final reviews = await ref
      .watch(reviewRepositoryProvider)
      .listForSeller(userId);
  final rentals = await ref
      .watch(rentalRepositoryProvider)
      .listForSeller(userId);
  return UserReputation.calculate(
    userId: userId,
    reviews: reviews,
    rentals: rentals,
  );
});
