// lib/features/home/providers/home_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/mosque_model.dart';
import '../../../data/datasources/local/mock_mosque_datasource.dart';
import '../../mosques/providers/mosques_provider.dart';
import '../../settings/providers/settings_provider.dart';

class HomeState {
  final List<MosqueModel> nearbyMosques;
  final MosqueModel? selectedMosque;
  final double radiusMeters;
  final bool isDetailSheetOpen;

  const HomeState({
    required this.nearbyMosques,
    this.selectedMosque,
    this.radiusMeters = 400,
    this.isDetailSheetOpen = false,
  });

  HomeState copyWith({
    List<MosqueModel>? nearbyMosques,
    Object? selectedMosque = _sentinel,
    double? radiusMeters,
    bool? isDetailSheetOpen,
  }) {
    return HomeState(
      nearbyMosques: nearbyMosques ?? this.nearbyMosques,
      selectedMosque: selectedMosque == _sentinel
          ? this.selectedMosque
          : selectedMosque as MosqueModel?,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      isDetailSheetOpen: isDetailSheetOpen ?? this.isDetailSheetOpen,
    );
  }
}

const _sentinel = Object();

class HomeNotifier extends Notifier<HomeState> {
  double? _overrideRadius;

  @override
  HomeState build() {
    final settings = ref.watch(settingsProvider);
    final all = ref.watch(mosquesStreamProvider).valueOrNull ??
        MockMosqueDataSource.getAll();
    final radius = _overrideRadius ?? settings.radiusInMeters;
    final nearby = _filterByRadius(all, radius);
    return HomeState(
      nearbyMosques: nearby,
      selectedMosque: nearby.isNotEmpty ? nearby.first : null,
      radiusMeters: radius,
    );
  }

  List<MosqueModel> _filterByRadius(List<MosqueModel> all, double radius) {
    final list = all.where((m) => m.distance <= radius).toList()
      ..sort((a, b) => a.distance.compareTo(b.distance));
    // If none in strict radius (e.g. user is far from Cairo seed), show nearest 5
    if (list.isEmpty && all.isNotEmpty) {
      final sorted = List<MosqueModel>.from(all)
        ..sort((a, b) => a.distance.compareTo(b.distance));
      return sorted.take(5).toList();
    }
    return list;
  }

  void selectMosque(MosqueModel mosque) {
    state = state.copyWith(selectedMosque: mosque, isDetailSheetOpen: false);
  }

  void setRadius(double meters) {
    _overrideRadius = meters;
    final all = ref.read(mosquesStreamProvider).valueOrNull ??
        MockMosqueDataSource.getAll();
    final nearby = _filterByRadius(all, meters);
    state = state.copyWith(
      nearbyMosques: nearby,
      radiusMeters: meters,
      selectedMosque: nearby.isNotEmpty ? nearby.first : null,
    );
  }

  void openDetailSheet() => state = state.copyWith(isDetailSheetOpen: true);
  void closeDetailSheet() => state = state.copyWith(isDetailSheetOpen: false);
}

final homeProvider = NotifierProvider<HomeNotifier, HomeState>(
  HomeNotifier.new,
);
