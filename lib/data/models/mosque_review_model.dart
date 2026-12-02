// lib/data/models/mosque_review_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class MosqueReviewModel {
  final String id;
  final String mosqueId;
  final String mosqueName;
  final String authorUid;
  final String authorName;
  final bool isPositive;
  final int rating; // 1..5
  final String comment;
  final String? reason;
  final String photoBase64;
  final DateTime createdAt;

  const MosqueReviewModel({
    required this.id,
    required this.mosqueId,
    required this.mosqueName,
    required this.authorUid,
    required this.authorName,
    required this.isPositive,
    required this.rating,
    required this.comment,
    this.reason,
    required this.photoBase64,
    required this.createdAt,
  });

  factory MosqueReviewModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return MosqueReviewModel(
      id: doc.id,
      mosqueId: data['mosqueId'] as String? ?? '',
      mosqueName: data['mosqueName'] as String? ?? '',
      authorUid: data['authorUid'] as String? ?? '',
      authorName: data['authorName'] as String? ?? 'مصلٍ',
      isPositive: data['isPositive'] as bool? ?? true,
      rating: (data['rating'] as num?)?.toInt() ?? 5,
      comment: data['comment'] as String? ?? '',
      reason: data['reason'] as String?,
      photoBase64: data['photoBase64'] as String? ?? '',
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'mosqueId': mosqueId,
      'mosqueName': mosqueName,
      'authorUid': authorUid,
      'authorName': authorName,
      'isPositive': isPositive,
      'rating': rating,
      'comment': comment,
      if (reason != null && reason!.isNotEmpty) 'reason': reason,
      'photoBase64': photoBase64,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
