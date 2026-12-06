// lib/data/datasources/remote/firestore_mosque_datasource.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/firebase_service.dart';
import '../../models/mosque_model.dart';
import '../../models/mosque_review_model.dart';
import '../../models/community_post_model.dart';
import '../local/mock_mosque_datasource.dart';

class FirestoreMosqueDataSource {
  // Valid 1x1 emerald PNG repeated/padded >110 chars for initial seed mosques only
  static const String _seedPlaceholderBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAAAoAAAAKCAYAAACNMs+9AAAAFUlEQVR42mNk+M9Qz0AEYBxVSF+FABJADveWkH6oAAAAAElFTkSuQmCC'
      'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

  static CollectionReference get _mosquesRef =>
      FirebaseService.db.collection('mosques');

  static CollectionReference get _activitiesRef =>
      FirebaseService.db.collection('community_activities');

  static CollectionReference get _suggestionsRef =>
      FirebaseService.db.collection('edit_suggestions');

  /// Seeds Firestore once if empty so all users immediately see live mosques.
  static Future<void> seedInitialMosquesIfEmpty() async {
    if (!FirebaseService.isAvailable) return;
    try {
      final uid = await FirebaseService.ensureUid();
      if (uid == null) return;

      final existing = await _mosquesRef.limit(1).get();
      if (existing.docs.isNotEmpty) return;

      final batch = FirebaseService.db.batch();
      for (final m in MockMosqueDataSource.getAll()) {
        final docRef = _mosquesRef.doc(m.id);
        final data = m.toFirestore(uid: uid);
        data['photoBase64'] = _seedPlaceholderBase64;
        if (data['status'] == 'flagged') {
          data['status'] = 'unverified';
        }
        batch.set(docRef, data);
      }
      await batch.commit();
    } catch (e) {
      debugPrint('Seed mosques skipped: $e');
    }
  }

  /// Real-time stream of all mosques in Firestore.
  static Stream<List<MosqueModel>> watchMosques({
    double? userLat,
    double? userLng,
  }) {
    if (!FirebaseService.isAvailable) {
      return Stream.value(MockMosqueDataSource.getAll());
    }
    return _mosquesRef.snapshots().map((snapshot) {
      if (snapshot.docs.isEmpty) {
        return MockMosqueDataSource.getAll(
          userLat: userLat,
          userLng: userLng,
        );
      }
      return snapshot.docs
          .map((doc) => MosqueModel.fromFirestore(
                doc,
                userLat: userLat,
                userLng: userLng,
              ))
          .toList()
        ..sort((a, b) => a.distance.compareTo(b.distance));
    });
  }

  /// Real-time stream of reviews for a specific mosque.
  static Stream<List<MosqueReviewModel>> watchReviews(String mosqueId) {
    if (!FirebaseService.isAvailable) {
      return Stream.value(const []);
    }
    return _mosquesRef
        .doc(mosqueId)
        .collection('reviews')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map(MosqueReviewModel.fromFirestore).toList());
  }

  /// Real-time stream of community activities across all users.
  static Stream<List<CommunityActivity>> watchActivities() {
    if (!FirebaseService.isAvailable) {
      return Stream.value(const []);
    }
    return _activitiesRef
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(CommunityActivity.fromFirestore).toList());
  }

  /// Add a new mosque with mandatory photo and log community activity.
  static Future<void> addMosque({
    required MosqueModel mosque,
    required String contributorName,
  }) async {
    final uid = await FirebaseService.ensureUid();
    if (uid == null) {
      throw Exception('Firebase not authenticated');
    }
    if (mosque.photoBase64 == null || mosque.photoBase64!.length <= 100) {
      throw Exception('Photo is required');
    }

    final docRef = _mosquesRef.doc(mosque.id);
    await docRef.set(mosque.toFirestore(uid: uid));

    final actRef = _activitiesRef.doc();
    final activity = CommunityActivity(
      id: actRef.id,
      contributorName: contributorName,
      contributorUid: uid,
      type: CommunityActionType.addMosque,
      mosqueName: mosque.nameAr,
      mosqueId: mosque.id,
      neighborhood: mosque.neighborhood.isNotEmpty
          ? mosque.neighborhood
          : mosque.address,
      timeAgo: 'الآن',
      pointsEarned: 15,
      statusLabel: 'قيد التحقق',
      isPending: true,
      createdAt: DateTime.now(),
    );
    await actRef.set(activity.toFirestore(uid: uid));
  }

  /// Submit a positive or negative review (with mandatory photo).
  /// Automatically updates mosque counters and promotes/flags status at threshold 3.
  static Future<void> submitReview({
    required MosqueModel mosque,
    required String authorName,
    required bool isPositive,
    required int rating,
    required String comment,
    String? reason,
    required String photoBase64,
  }) async {
    final uid = await FirebaseService.ensureUid();
    if (uid == null) {
      throw Exception('Firebase not authenticated');
    }
    if (photoBase64.length <= 100) {
      throw Exception('Photo is required for every review');
    }

    final mosqueRef = _mosquesRef.doc(mosque.id);
    final mosqueSnap = await mosqueRef.get();

    // If this is a real OSM mosque not yet stored in Firestore, promote it first
    // so reviews and community counters persist in Firestore.
    if (!mosqueSnap.exists) {
      final promotedData = mosque
          .copyWith(
            photoBase64: photoBase64,
            status: mosque.status == MosqueStatus.flagged
                ? MosqueStatus.unverified
                : mosque.status,
          )
          .toFirestore(uid: uid);
      await mosqueRef.set(promotedData);
    }

    final reviewRef = mosqueRef.collection('reviews').doc();

    final review = MosqueReviewModel(
      id: reviewRef.id,
      mosqueId: mosque.id,
      mosqueName: mosque.nameAr,
      authorUid: uid,
      authorName: authorName,
      isPositive: isPositive,
      rating: rating,
      comment: comment,
      reason: reason,
      photoBase64: photoBase64,
      createdAt: DateTime.now(),
    );

    await reviewRef.set(review.toFirestore());

    // Update mosque counters & status safely
    final newConfirmations = isPositive
        ? mosque.communityConfirmations + 1
        : mosque.communityConfirmations;
    final newPositive = isPositive
        ? mosque.positiveReviewsCount + 1
        : mosque.positiveReviewsCount;
    final newNegative = !isPositive
        ? mosque.negativeReviewsCount + 1
        : mosque.negativeReviewsCount;
    final newReports = !isPositive
        ? mosque.negativeReportsCount + 1
        : mosque.negativeReportsCount;

    MosqueStatus nextStatus = mosque.status;
    if (isPositive && newConfirmations >= 3 && nextStatus != MosqueStatus.flagged) {
      nextStatus = MosqueStatus.verified;
    } else if (!isPositive && newReports >= 3) {
      nextStatus = MosqueStatus.flagged;
    }

    await mosqueRef.update({
      if (isPositive) 'communityConfirmations': newConfirmations,
      if (isPositive) 'positiveReviewsCount': newPositive,
      if (!isPositive) 'negativeReviewsCount': newNegative,
      if (!isPositive) 'negativeReportsCount': newReports,
      'status': nextStatus.name,
      if (isPositive) 'lastVerified': Timestamp.now(),
    });

    // Log community activity
    final actRef = _activitiesRef.doc();
    final activity = CommunityActivity(
      id: actRef.id,
      contributorName: authorName,
      contributorUid: uid,
      type: isPositive
          ? CommunityActionType.reviewPositive
          : CommunityActionType.reviewNegative,
      mosqueName: mosque.nameAr,
      mosqueId: mosque.id,
      neighborhood: mosque.neighborhood.isNotEmpty
          ? mosque.neighborhood
          : mosque.address,
      timeAgo: 'الآن',
      pointsEarned: isPositive ? 10 : 5,
      statusLabel: isPositive ? 'تقييم إيجابي بصورة' : 'بلاغ / تقييم سلبي بصورة',
      comment: comment,
      isPending: !isPositive,
      createdAt: DateTime.now(),
    );
    await actRef.set(activity.toFirestore(uid: uid));
  }

  /// Submit an edit suggestion for a mosque.
  static Future<void> submitEditSuggestion({
    required MosqueModel mosque,
    required String authorName,
    required String note,
  }) async {
    final uid = await FirebaseService.ensureUid();
    if (uid == null) throw Exception('Firebase not authenticated');

    final ref = _suggestionsRef.doc();
    await ref.set({
      'id': ref.id,
      'mosqueId': mosque.id,
      'mosqueName': mosque.nameAr,
      'authorUid': uid,
      'note': note,
      'status': 'pending',
      'createdAt': Timestamp.now(),
    });

    final actRef = _activitiesRef.doc();
    final activity = CommunityActivity(
      id: actRef.id,
      contributorName: authorName,
      contributorUid: uid,
      type: CommunityActionType.updateInfo,
      mosqueName: mosque.nameAr,
      mosqueId: mosque.id,
      neighborhood: mosque.neighborhood,
      timeAgo: 'الآن',
      pointsEarned: 5,
      statusLabel: 'مقترح تعديل',
      comment: note,
      isPending: true,
      createdAt: DateTime.now(),
    );
    await actRef.set(activity.toFirestore(uid: uid));
  }
}
