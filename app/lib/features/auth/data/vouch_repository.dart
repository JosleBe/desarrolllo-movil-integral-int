import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/user.dart';

abstract interface class VouchRepository {
  Future<VouchStatus> statusFor(String userId);

  Future<VouchStatus> request(String userId);
}

class MockVouchRepository implements VouchRepository {
  MockVouchRepository()
    : _statuses = <String, VouchStatus>{
        'u-demo': VouchStatus.none,
        'u-laura': VouchStatus.endorsed,
        'u-pedro': VouchStatus.pending,
      };

  final Map<String, VouchStatus> _statuses;

  @override
  Future<VouchStatus> statusFor(String userId) async =>
      _statuses[userId] ?? VouchStatus.none;

  @override
  Future<VouchStatus> request(String userId) async {
    final current = await statusFor(userId);
    if (current == VouchStatus.none) {
      _statuses[userId] = VouchStatus.pending;
    }
    return _statuses[userId] ?? VouchStatus.none;
  }
}

final vouchRepositoryProvider = Provider<VouchRepository>((ref) {
  return MockVouchRepository();
});

final vouchStatusProvider = FutureProvider.family<VouchStatus, String>((
  ref,
  userId,
) {
  return ref.watch(vouchRepositoryProvider).statusFor(userId);
});

final requestVouchProvider = Provider<RequestVouch>(RequestVouch.new);

class RequestVouch {
  RequestVouch(this._ref);

  final Ref _ref;

  Future<VouchStatus> call(String userId) async {
    final status = await _ref.read(vouchRepositoryProvider).request(userId);
    _ref.invalidate(vouchStatusProvider(userId));
    return status;
  }
}
