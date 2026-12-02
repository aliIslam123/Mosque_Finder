// lib/features/community/providers/community_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/firebase_service.dart';
import '../../../data/models/community_post_model.dart';
import '../../../data/models/mosque_model.dart';
import '../../../data/datasources/local/mock_community_datasource.dart';
import '../../../data/datasources/remote/firestore_mosque_datasource.dart';
import '../../settings/providers/settings_provider.dart';

final communityActivitiesStreamProvider =
    StreamProvider<List<CommunityActivity>>((ref) {
  if (!FirebaseService.isAvailable) {
    return Stream.value(MockCommunityDataSource.getActivities());
  }
  return FirestoreMosqueDataSource.watchActivities();
});

class CommunityState {
  final List<CommunityActivity> activities;
  final bool isLoading;
  final CommunityActionType? filterType;

  const CommunityState({
    required this.activities,
    this.isLoading = false,
    this.filterType,
  });

  List<CommunityActivity> get filteredActivities {
    if (filterType == null) return activities;
    return activities.where((a) => a.type == filterType).toList();
  }

  CommunityState copyWith({
    List<CommunityActivity>? activities,
    bool? isLoading,
    Object? filterType = _sentinel,
  }) {
    return CommunityState(
      activities: activities ?? this.activities,
      isLoading: isLoading ?? this.isLoading,
      filterType: filterType == _sentinel
          ? this.filterType
          : filterType as CommunityActionType?,
    );
  }
}

const _sentinel = Object();

class CommunityNotifier extends Notifier<CommunityState> {
  CommunityActionType? _filterType;

  @override
  CommunityState build() {
    final asyncActivities = ref.watch(communityActivitiesStreamProvider);
    final list = asyncActivities.valueOrNull ??
        MockCommunityDataSource.getActivities();
    return CommunityState(
      activities: list,
      isLoading: asyncActivities.isLoading,
      filterType: _filterType,
    );
  }

  void setFilter(CommunityActionType? type) {
    _filterType = type;
    state = state.copyWith(filterType: type);
  }

  Future<void> submitAddMosque(MosqueModel mosque) async {
    final settings = ref.read(settingsProvider);
    if (FirebaseService.isAvailable) {
      await FirestoreMosqueDataSource.addMosque(
        mosque: mosque,
        contributorName: settings.contributorName,
      );
    } else {
      final activity = CommunityActivity(
        id: 'act_${DateTime.now().millisecondsSinceEpoch}',
        contributorName: settings.contributorName,
        type: CommunityActionType.addMosque,
        mosqueName: mosque.nameAr,
        mosqueId: mosque.id,
        neighborhood: mosque.neighborhood,
        timeAgo: 'الآن',
        pointsEarned: 15,
        statusLabel: 'قيد التحقق',
        isPending: true,
        createdAt: DateTime.now(),
      );
      state = state.copyWith(activities: [activity, ...state.activities]);
    }
    await ref.read(settingsProvider.notifier).addPoints(15);
  }

  Future<void> submitReview({
    required MosqueModel mosque,
    required bool isPositive,
    required int rating,
    required String comment,
    String? reason,
    required String photoBase64,
  }) async {
    final settings = ref.read(settingsProvider);
    if (FirebaseService.isAvailable) {
      await FirestoreMosqueDataSource.submitReview(
        mosque: mosque,
        authorName: settings.contributorName,
        isPositive: isPositive,
        rating: rating,
        comment: comment,
        reason: reason,
        photoBase64: photoBase64,
      );
    } else {
      final activity = CommunityActivity(
        id: 'act_${DateTime.now().millisecondsSinceEpoch}',
        contributorName: settings.contributorName,
        type: isPositive
            ? CommunityActionType.reviewPositive
            : CommunityActionType.reviewNegative,
        mosqueName: mosque.nameAr,
        mosqueId: mosque.id,
        neighborhood: mosque.neighborhood,
        timeAgo: 'الآن',
        pointsEarned: isPositive ? 10 : 5,
        statusLabel: isPositive ? 'تقييم إيجابي بصورة' : 'بلاغ بصورة',
        comment: comment,
        isPending: !isPositive,
        createdAt: DateTime.now(),
      );
      state = state.copyWith(activities: [activity, ...state.activities]);
    }
    if (isPositive) {
      await ref.read(settingsProvider.notifier).markMosqueConfirmed(mosque.id);
    }
    await ref.read(settingsProvider.notifier).addPoints(isPositive ? 10 : 5);
  }
}

final communityProvider = NotifierProvider<CommunityNotifier, CommunityState>(
  CommunityNotifier.new,
);
