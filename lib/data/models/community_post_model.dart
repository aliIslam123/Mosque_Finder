// lib/data/models/community_post_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

enum CommunityActionType {
  addMosque,
  confirmMosque,
  reportMosque,
  updateInfo,
  updateFacility,
  reviewPositive,
  reviewNegative,
}

class CommunityActivity {
  final String id;
  final String contributorName;
  final String? contributorUid;
  final CommunityActionType type;
  final String mosqueName;
  final String? mosqueId;
  final String neighborhood;
  final String timeAgo;
  final int? pointsEarned;
  final String? statusLabel;
  final String? comment;
  final String? photoBase64;
  final bool isPending;
  final DateTime? createdAt;

  const CommunityActivity({
    required this.id,
    required this.contributorName,
    this.contributorUid,
    required this.type,
    required this.mosqueName,
    this.mosqueId,
    required this.neighborhood,
    required this.timeAgo,
    this.pointsEarned,
    this.statusLabel,
    this.comment,
    this.photoBase64,
    this.isPending = false,
    this.createdAt,
  });

  String getRelativeTime(bool isArabic) {
    if (createdAt == null) return timeAgo;
    final diff = DateTime.now().difference(createdAt!);
    if (diff.inMinutes < 1) return isArabic ? 'الآن' : 'Just now';
    if (diff.inMinutes < 60) {
      return isArabic ? 'منذ ${diff.inMinutes} دقيقة' : '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return isArabic ? 'منذ ${diff.inHours} ساعة' : '${diff.inHours}h ago';
    }
    return isArabic ? 'منذ ${diff.inDays} يوم' : '${diff.inDays}d ago';
  }

  static CommunityActionType _parseType(String? val) {
    for (final t in CommunityActionType.values) {
      if (t.name == val) return t;
    }
    return CommunityActionType.confirmMosque;
  }

  factory CommunityActivity.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final created = data['createdAt'] is Timestamp
        ? (data['createdAt'] as Timestamp).toDate()
        : null;
    return CommunityActivity(
      id: doc.id,
      contributorName: data['contributorName'] as String? ?? 'مصلٍ',
      contributorUid: data['contributorUid'] as String?,
      type: _parseType(data['type'] as String?),
      mosqueName: data['mosqueName'] as String? ?? '',
      mosqueId: data['mosqueId'] as String?,
      neighborhood: data['neighborhood'] as String? ?? '',
      timeAgo: data['timeAgo'] as String? ?? 'الآن',
      pointsEarned: (data['pointsEarned'] as num?)?.toInt(),
      statusLabel: data['statusLabel'] as String?,
      comment: data['comment'] as String?,
      photoBase64: data['photoBase64'] as String?,
      isPending: data['isPending'] as bool? ?? false,
      createdAt: created,
    );
  }

  Map<String, dynamic> toFirestore({required String uid}) {
    return {
      'id': id,
      'contributorUid': uid,
      'contributorName': contributorName,
      'type': type.name,
      'mosqueName': mosqueName,
      if (mosqueId != null) 'mosqueId': mosqueId,
      'neighborhood': neighborhood,
      'timeAgo': timeAgo,
      if (pointsEarned != null) 'pointsEarned': pointsEarned,
      if (statusLabel != null) 'statusLabel': statusLabel,
      if (comment != null && comment!.isNotEmpty) 'comment': comment,
      'isPending': isPending,
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime.now()),
    };
  }
}
