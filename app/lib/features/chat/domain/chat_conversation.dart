import '../../rentals/domain/rental_status.dart';

enum ChatStatus { open, closed }

/// Conversación entre las dos partes de una renta (HU-42).
class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.rentalId,
    required this.listingId,
    required this.listingTitle,
    required this.renterId,
    required this.renterName,
    required this.ownerId,
    required this.ownerName,
    this.status = ChatStatus.open,
  });

  final String id;
  final String rentalId;
  final String listingId;
  final String listingTitle;
  final String renterId;
  final String renterName;
  final String ownerId;
  final String ownerName;
  final ChatStatus status;

  bool participates(String userId) => userId == renterId || userId == ownerId;

  String otherUserId(String userId) => userId == renterId ? ownerId : renterId;

  String otherUserName(String userId) =>
      userId == renterId ? ownerName : renterName;

  ChatConversation copyWith({ChatStatus? status}) => ChatConversation(
    id: id,
    rentalId: rentalId,
    listingId: listingId,
    listingTitle: listingTitle,
    renterId: renterId,
    renterName: renterName,
    ownerId: ownerId,
    ownerName: ownerName,
    status: status ?? this.status,
  );
}

/// El chat solo existe mientras haya solicitud o renta activa (RN HU-42).
bool chatAllowedFor(RentalStatus status) => const {
  RentalStatus.pendingApproval,
  RentalStatus.approved,
  RentalStatus.requested,
  RentalStatus.paid,
  RentalStatus.confirmed,
  RentalStatus.inReception,
  RentalStatus.delivered,
  RentalStatus.onRent,
  RentalStatus.returned,
}.contains(status);
