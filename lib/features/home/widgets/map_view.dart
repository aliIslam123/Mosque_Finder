// lib/features/home/widgets/map_view.dart
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/services/location_service.dart';
import '../../../data/models/mosque_model.dart';
import '../../../data/models/settings_model.dart';
import '../../../shared/widgets/toast_widget.dart';
import '../../mosques/providers/mosques_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/home_provider.dart';

class MapView extends ConsumerStatefulWidget {
  const MapView({super.key});

  @override
  ConsumerState<MapView> createState() => _MapViewState();
}

class _MapViewState extends ConsumerState<MapView>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late AnimationController _pulseCtrl;
  int _tileStyleIndex = 0;
  bool _centeredOnceOnGps = false;
  bool _searchingNearest = false;

  // Crisp, detailed map layers (Google Maps Arabic Road, Satellite Hybrid, OSM, Dark)
  static const _tileUrls = [
    'https://mt1.google.com/vt/lyrs=m&hl=ar&x={x}&y={y}&z={z}',
    'https://mt1.google.com/vt/lyrs=y&hl=ar&x={x}&y={y}&z={z}',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _recenterToUser(
    LatLng center,
    bool isArabic,
    LocationResult? locResult,
  ) async {
    if (locResult?.needsGpsEnabled == true) {
      await LocationService.openLocationSettings();
    } else if (locResult?.status == LocationStatus.permissionDeniedForever) {
      await LocationService.openAppSettings();
    }
    ref.invalidate(locationResultProvider);
    ref.invalidate(userLocationProvider);
    ref.invalidate(osmMosquesProvider);
    _centeredOnceOnGps = false;
    _mapController.move(center, 15.8);
    if (!mounted) return;
    showAppToast(
      context,
      isArabic
          ? 'جاري تحديد موقعك الحالي وتحديث المساجد...'
          : 'Locating your GPS & refreshing mosques...',
      icon: Icons.my_location,
    );
  }

  void _cycleTileLayer(bool isArabic) {
    setState(() {
      _tileStyleIndex = (_tileStyleIndex + 1) % _tileUrls.length;
    });
    final labels = isArabic
        ? ['خريطة الشوارع (Google)', 'قمر صناعي (Satellite)', 'OpenStreetMap', 'الوضع الليلي']
        : ['Google Streets', 'Satellite Hybrid', 'OpenStreetMap', 'Dark Map'];
    showAppToast(context, labels[_tileStyleIndex], icon: Icons.layers_rounded);
  }

  Future<void> _findNearestMosque(bool isArabic) async {
    if (_searchingNearest) return;
    setState(() => _searchingNearest = true);

    try {
      final loc = await LocationService.getCurrentLocation();
      if (loc.needsGpsEnabled) {
        await LocationService.openLocationSettings();
      } else if (loc.status == LocationStatus.permissionDeniedForever) {
        await LocationService.openAppSettings();
      }

      ref.invalidate(locationResultProvider);
      ref.invalidate(userLocationProvider);
      ref.invalidate(osmMosquesProvider);
      await ref.read(osmMosquesProvider.future);

      final pos = loc.position ?? ref.read(userLocationProvider).valueOrNull;
      final all = ref.read(combinedMosquesProvider);

      // Filter out flagged/closed mosques; include both real map (blue) and community (green/yellow)
      final candidates = all
          .where((m) => m.status != MosqueStatus.flagged)
          .map((m) {
        if (pos == null) return m;
        final d = MosqueModel.calculateDistanceMeters(
          pos.latitude,
          pos.longitude,
          m.latitude,
          m.longitude,
        );
        return m.copyWith(distance: d);
      }).toList()
        ..sort((a, b) => a.distance.compareTo(b.distance));

      if (!mounted) return;

      if (candidates.isEmpty) {
        showAppToast(
          context,
          isArabic
              ? 'لم يتم العثور على مساجد قريبة حالياً'
              : 'No nearby mosques found right now',
          icon: Icons.mosque_outlined,
        );
        return;
      }

      final nearest = candidates.first;
      ref.read(homeProvider.notifier).selectMosque(nearest);
      _mapController.move(LatLng(nearest.latitude, nearest.longitude), 16.4);

      final name = isArabic ? nearest.nameAr : nearest.nameEn;
      final dist = nearest.distanceTextLocalized(isArabic);
      showAppToast(
        context,
        isArabic
            ? 'أقرب مسجد: $name ($dist)'
            : 'Nearest mosque: $name ($dist)',
        icon: Icons.near_me_rounded,
      );
    } finally {
      if (mounted) setState(() => _searchingNearest = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(homeProvider);
    final settings = ref.watch(settingsProvider);
    final locResult = ref.watch(locationResultProvider).valueOrNull;
    final userPos = ref.watch(userLocationProvider).valueOrNull;
    final osmAsync = ref.watch(osmMosquesProvider);
    final isArabic = settings.language == AppLanguage.arabic;

    final userLatLng = userPos != null
        ? LatLng(userPos.latitude, userPos.longitude)
        : const LatLng(30.0444, 31.2357);

    // Automatically center map once when real GPS arrives
    if (userPos != null && !_centeredOnceOnGps) {
      _centeredOnceOnGps = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mapController.move(userLatLng, 15.8);
        }
      });
    }

    final allDisplayMosques = ref.watch(combinedMosquesProvider);
    final selectedId = homeState.selectedMosque?.id;

    return Stack(
      children: [
        // ── Fullscreen Interactive Map ─────────────────────────────────
        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: userLatLng,
              initialZoom: 15.5,
              minZoom: 4,
              maxZoom: 20,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: _tileUrls[_tileStyleIndex],
                userAgentPackageName: 'com.example.mosque_finder',
              ),

              // Exploration Radius Circle in real meters
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: userLatLng,
                    radius: homeState.radiusMeters,
                    useRadiusInMeter: true,
                    color: AppColors.primary.withAlpha(20),
                    borderColor: AppColors.primary.withAlpha(130),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),

              // Real Mosque Markers + User Live GPS Pin
              MarkerLayer(
                markers: [
                  // User live GPS location marker
                  Marker(
                    point: userLatLng,
                    width: 44,
                    height: 44,
                    child: _UserGpsPin(controller: _pulseCtrl),
                  ),

                  // Unselected mosque pins first, selected mosque last (on top)
                  ...allDisplayMosques
                      .where((m) => m.id != selectedId)
                      .map((mosque) => _buildMosqueMarker(
                            mosque,
                            isSelected: false,
                            isArabic: isArabic,
                          )),
                  ...allDisplayMosques
                      .where((m) => m.id == selectedId)
                      .map((mosque) => _buildMosqueMarker(
                            mosque,
                            isSelected: true,
                            isArabic: isArabic,
                          )),
                ],
              ),
            ],
          ),
        ),

        // ── Clean Top Control Bar (Radius + Qibla + Loading) ───────────
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.appBarHeight + 8,
                AppSpacing.md,
                0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MapTopBar(
                    isArabic: isArabic,
                    isLoadingMosques: osmAsync.isLoading,
                    mosquesCount: allDisplayMosques.length,
                  ),
                  if (locResult != null &&
                      (locResult.needsGpsEnabled || locResult.needsPermission))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: GestureDetector(
                        onTap: () =>
                            _recenterToUser(userLatLng, isArabic, locResult),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.error,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusFull),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.error.withAlpha(60),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.location_off_rounded,
                                  size: 16, color: Colors.white),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  locResult.needsGpsEnabled
                                      ? (isArabic
                                          ? 'خدمة الموقع مغلقة — اضغط لتفعيل GPS'
                                          : 'GPS is off — Tap to enable')
                                      : (isArabic
                                          ? 'صلاحية الموقع مرفوضة — اضغط للتفعيل'
                                          : 'Location denied — Tap to grant'),
                                  style: AppTextStyles.labelSm.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        // ── Find Nearest Mosque Button (Left) ──────────────────────────
        Positioned(
          left: AppSpacing.md,
          bottom: 205,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Compact color legend pill
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest.withAlpha(238),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniDot(
                      color: const Color(0xFF1A73E8),
                      label: isArabic ? 'خريطة' : 'Map',
                    ),
                    const SizedBox(width: 8),
                    _MiniDot(
                      color: AppColors.primary,
                      label: isArabic ? 'مؤكد' : 'Verified',
                    ),
                    const SizedBox(width: 8),
                    _MiniDot(
                      color: AppColors.unverified,
                      label: isArabic ? 'مجتمع' : 'Pending',
                    ),
                  ],
                ),
              ),
              Material(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                elevation: 5,
                shadowColor: AppColors.primary.withAlpha(110),
                child: InkWell(
                  onTap:
                      _searchingNearest ? null : () => _findNearestMosque(isArabic),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_searchingNearest)
                          const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        else
                          const Icon(
                            Icons.near_me_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        const SizedBox(width: 7),
                        Text(
                          _searchingNearest
                              ? (isArabic ? 'جاري البحث...' : 'Searching...')
                              : (isArabic ? 'أقرب مسجد' : 'Nearest Mosque'),
                          style: AppTextStyles.labelMd.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // ── Google-Maps-Style Side Action Buttons ──────────────────────
        Positioned(
          right: AppSpacing.md,
          bottom: 205,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MapFab(
                icon: Icons.my_location_rounded,
                color: AppColors.primary,
                onTap: () => _recenterToUser(userLatLng, isArabic, locResult),
              ),
              const SizedBox(height: 10),
              _MapFab(
                icon: Icons.layers_rounded,
                onTap: () => _cycleTileLayer(isArabic),
              ),
              const SizedBox(height: 10),
              _MapFab(
                icon: Icons.add_location_alt_rounded,
                color: Colors.white,
                backgroundColor: AppColors.primary,
                onTap: () => context.push('/add-mosque'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Marker _buildMosqueMarker(
    MosqueModel mosque, {
    required bool isSelected,
    required bool isArabic,
  }) {
    return Marker(
      point: LatLng(mosque.latitude, mosque.longitude),
      width: isSelected ? 170 : 38,
      height: isSelected ? 74 : 38,
      alignment: isSelected ? Alignment.topCenter : Alignment.center,
      child: GestureDetector(
        onTap: () {
          ref.read(homeProvider.notifier).selectMosque(mosque);
          _mapController.move(
            LatLng(mosque.latitude, mosque.longitude),
            _mapController.camera.zoom < 15.5 ? 16.0 : _mapController.camera.zoom,
          );
        },
        child: _MapMosquePin(
          mosque: mosque,
          isSelected: isSelected,
          isArabic: isArabic,
        ),
      ),
    );
  }
}

class _UserGpsPin extends StatelessWidget {
  final AnimationController controller;

  const _UserGpsPin({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final scale = 0.7 + (controller.value * 0.7);
        final alpha = ((1.0 - controller.value) * 120).toInt();
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: scale,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1A73E8).withAlpha(alpha),
                ),
              ),
            ),
            Container(
              width: 17,
              height: 17,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1A73E8),
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(60),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MapMosquePin extends StatelessWidget {
  final MosqueModel mosque;
  final bool isSelected;
  final bool isArabic;

  const _MapMosquePin({
    required this.mosque,
    required this.isSelected,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final Color pinColor;
    if (mosque.source == MosqueSource.mapPlace) {
      pinColor = const Color(0xFF1A73E8);
    } else {
      pinColor = switch (mosque.status) {
        MosqueStatus.verified => AppColors.primary,
        MosqueStatus.unverified => AppColors.unverified,
        MosqueStatus.flagged => AppColors.flagged,
      };
    }

    if (!isSelected) {
      return Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: pinColor,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(65),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Icon(
          Icons.mosque_rounded,
          color: Colors.white,
          size: 16,
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: pinColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(55),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            '${isArabic ? mosque.nameAr : mosque.nameEn} • ${mosque.distanceTextLocalized(isArabic)}',
            style: AppTextStyles.labelSm.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: pinColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.8),
            boxShadow: [
              BoxShadow(
                color: pinColor.withAlpha(130),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Icon(
            Icons.mosque_rounded,
            color: Colors.white,
            size: 20,
          ),
        ),
      ],
    );
  }
}

class _MapFab extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final Color? backgroundColor;
  final VoidCallback onTap;

  const _MapFab({
    required this.icon,
    this.color,
    this.backgroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor ?? AppColors.surfaceLowest,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: Colors.black.withAlpha(55),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 46,
          height: 46,
          child: Icon(
            icon,
            color: color ?? AppColors.onSurface,
            size: 22,
          ),
        ),
      ),
    );
  }
}

class _MapTopBar extends ConsumerWidget {
  final bool isArabic;
  final bool isLoadingMosques;
  final int mosquesCount;

  const _MapTopBar({
    required this.isArabic,
    required this.isLoadingMosques,
    required this.mosquesCount,
  });

  String _formatRadius(double r, bool isArabic) {
    if (r >= 1000) {
      final km = (r / 1000).toStringAsFixed(0);
      return isArabic ? '$km كم' : '${km}km';
    }
    return isArabic ? '${r.toInt()} م' : '${r.toInt()}m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeState = ref.watch(homeProvider);
    final radii = [400.0, 800.0, 2000.0, 5000.0];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest.withAlpha(245),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(28),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          if (isLoadingMosques)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                Icons.mosque_rounded,
                size: 18,
                color: AppColors.primary,
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: radii.map((r) {
                  final active = homeState.radiusMeters == r;
                  return GestureDetector(
                    onTap: () => ref.read(homeProvider.notifier).setRadius(r),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.primary
                            : AppColors.surfaceContainer,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusFull),
                      ),
                      child: Text(
                        _formatRadius(r, isArabic),
                        style: AppTextStyles.labelSm.copyWith(
                          fontSize: 11,
                          color:
                              active ? Colors.white : AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => context.go('/qibla'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primaryMuted,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.explore_rounded,
                      size: 15, color: AppColors.primary),
                  const SizedBox(width: 4),
                  Text(
                    isArabic ? 'القبلة' : 'Qibla',
                    style: AppTextStyles.labelSm.copyWith(
                      fontSize: 11,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniDot extends StatelessWidget {
  final Color color;
  final String label;

  const _MiniDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTextStyles.labelSm.copyWith(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppColors.onSurface,
          ),
        ),
      ],
    );
  }
}
