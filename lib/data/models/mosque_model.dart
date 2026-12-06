// lib/data/models/mosque_model.dart
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';

enum MosqueStatus { verified, unverified, flagged }

enum MosqueSource { appCommunity, mapPlace }

class MosqueFacilities {
  final bool womenPrayerArea;
  final bool wuduFacilities;
  final bool parking;
  final bool wheelchairAccess;
  final bool airConditioning;
  final bool library;

  const MosqueFacilities({
    this.womenPrayerArea = false,
    this.wuduFacilities = true,
    this.parking = false,
    this.wheelchairAccess = false,
    this.airConditioning = false,
    this.library = false,
  });

  factory MosqueFacilities.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const MosqueFacilities();
    return MosqueFacilities(
      womenPrayerArea: map['womenPrayerArea'] as bool? ?? false,
      wuduFacilities: map['wuduFacilities'] as bool? ?? true,
      parking: map['parking'] as bool? ?? false,
      wheelchairAccess: map['wheelchairAccess'] as bool? ?? false,
      airConditioning: map['airConditioning'] as bool? ?? false,
      library: map['library'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'womenPrayerArea': womenPrayerArea,
        'wuduFacilities': wuduFacilities,
        'parking': parking,
        'wheelchairAccess': wheelchairAccess,
        'airConditioning': airConditioning,
        'library': library,
      };
}

class IqamaTimes {
  final String fajr;
  final String dhuhr;
  final String asr;
  final String maghrib;
  final String isha;

  const IqamaTimes({
    required this.fajr,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  factory IqamaTimes.fromMap(Map<String, dynamic>? map) {
    if (map == null) {
      return const IqamaTimes(
        fajr: '٥:٠٠ ص',
        dhuhr: '١٢:٤٥ م',
        asr: '٣:٤٥ م',
        maghrib: '٦:٠٥ م',
        isha: '٧:٣٠ م',
      );
    }
    return IqamaTimes(
      fajr: map['fajr'] as String? ?? '—',
      dhuhr: map['dhuhr'] as String? ?? '—',
      asr: map['asr'] as String? ?? '—',
      maghrib: map['maghrib'] as String? ?? '—',
      isha: map['isha'] as String? ?? '—',
    );
  }

  Map<String, dynamic> toMap() => {
        'fajr': fajr,
        'dhuhr': dhuhr,
        'asr': asr,
        'maghrib': maghrib,
        'isha': isha,
      };
}

class PrayerTimes {
  final String fajr;
  final String sunrise;
  final String dhuhr;
  final String asr;
  final String maghrib;
  final String isha;

  const PrayerTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  factory PrayerTimes.fromMap(Map<String, dynamic>? map) {
    if (map == null) {
      return const PrayerTimes(
        fajr: '٤:٥٢ ص',
        sunrise: '٦:١٠ ص',
        dhuhr: '١٢:٠٤ م',
        asr: '٣:٢٨ م',
        maghrib: '٦:٠١ م',
        isha: '٧:١٩ م',
      );
    }
    return PrayerTimes(
      fajr: map['fajr'] as String? ?? '—',
      sunrise: map['sunrise'] as String? ?? '—',
      dhuhr: map['dhuhr'] as String? ?? '—',
      asr: map['asr'] as String? ?? '—',
      maghrib: map['maghrib'] as String? ?? '—',
      isha: map['isha'] as String? ?? '—',
    );
  }

  Map<String, dynamic> toMap() => {
        'fajr': fajr,
        'sunrise': sunrise,
        'dhuhr': dhuhr,
        'asr': asr,
        'maghrib': maghrib,
        'isha': isha,
      };
}

class MosqueModel {
  final String id;
  final String nameAr;
  final String nameEn;
  final String neighborhood;
  final String address;
  final double distance; // in meters
  final double latitude;
  final double longitude;
  final MosqueStatus status;
  final MosqueSource source;
  final MosqueFacilities facilities;
  final PrayerTimes prayerTimes;
  final IqamaTimes iqamaTimes;
  final String? description;
  final String? phone;
  final int communityConfirmations;
  final int negativeReportsCount;
  final int positiveReviewsCount;
  final int negativeReviewsCount;
  final String? photoBase64;
  final String? addedByUid;
  final String? addedByName;
  final DateTime? lastVerified;
  final DateTime? createdAt;

  const MosqueModel({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.neighborhood,
    required this.address,
    required this.distance,
    required this.latitude,
    required this.longitude,
    required this.status,
    this.source = MosqueSource.appCommunity,
    required this.facilities,
    required this.prayerTimes,
    required this.iqamaTimes,
    this.description,
    this.phone,
    this.communityConfirmations = 0,
    this.negativeReportsCount = 0,
    this.positiveReviewsCount = 0,
    this.negativeReviewsCount = 0,
    this.photoBase64,
    this.addedByUid,
    this.addedByName,
    this.lastVerified,
    this.createdAt,
  });

  /// Dynamically determine the next prayer based on current time of day
  String get nextPrayerName {
    final hour = DateTime.now().hour;
    if (hour < 5) return 'الفجر';
    if (hour < 12) return 'الظهر';
    if (hour < 15) return 'العصر';
    if (hour < 18) return 'المغرب';
    if (hour < 20) return 'العشاء';
    return 'الفجر';
  }

  String nextPrayerNameLocalized(bool isArabic) {
    final hour = DateTime.now().hour;
    if (hour < 5) return isArabic ? 'الفجر' : 'Fajr';
    if (hour < 12) return isArabic ? 'الظهر' : 'Dhuhr';
    if (hour < 15) return isArabic ? 'العصر' : 'Asr';
    if (hour < 18) return isArabic ? 'المغرب' : 'Maghrib';
    if (hour < 20) return isArabic ? 'العشاء' : 'Isha';
    return isArabic ? 'الفجر' : 'Fajr';
  }

  String get nextIqamaTime {
    final hour = DateTime.now().hour;
    if (hour < 5) return iqamaTimes.fajr;
    if (hour < 12) return iqamaTimes.dhuhr;
    if (hour < 15) return iqamaTimes.asr;
    if (hour < 18) return iqamaTimes.maghrib;
    if (hour < 20) return iqamaTimes.isha;
    return iqamaTimes.fajr;
  }

  bool get isVerified => status == MosqueStatus.verified;
  bool get isFlagged => status == MosqueStatus.flagged;

  String get distanceText {
    if (distance < 1000) {
      return '${distance.round()} م';
    }
    return '${(distance / 1000).toStringAsFixed(1)} كم';
  }

  String distanceTextLocalized(bool isArabic) {
    if (distance < 1000) {
      return isArabic ? '${distance.round()} م' : '${distance.round()} m';
    }
    return isArabic
        ? '${(distance / 1000).toStringAsFixed(1)} كم'
        : '${(distance / 1000).toStringAsFixed(1)} km';
  }

  MosqueModel copyWith({
    MosqueStatus? status,
    int? communityConfirmations,
    int? negativeReportsCount,
    int? positiveReviewsCount,
    int? negativeReviewsCount,
    double? distance,
    String? photoBase64,
    DateTime? lastVerified,
  }) {
    return MosqueModel(
      id: id,
      nameAr: nameAr,
      nameEn: nameEn,
      neighborhood: neighborhood,
      address: address,
      distance: distance ?? this.distance,
      latitude: latitude,
      longitude: longitude,
      status: status ?? this.status,
      source: source,
      facilities: facilities,
      prayerTimes: prayerTimes,
      iqamaTimes: iqamaTimes,
      description: description,
      phone: phone,
      communityConfirmations:
          communityConfirmations ?? this.communityConfirmations,
      negativeReportsCount: negativeReportsCount ?? this.negativeReportsCount,
      positiveReviewsCount: positiveReviewsCount ?? this.positiveReviewsCount,
      negativeReviewsCount: negativeReviewsCount ?? this.negativeReviewsCount,
      photoBase64: photoBase64 ?? this.photoBase64,
      addedByUid: addedByUid,
      addedByName: addedByName,
      lastVerified: lastVerified ?? this.lastVerified,
      createdAt: createdAt,
    );
  }

  static MosqueStatus _parseStatus(String? val) {
    switch (val) {
      case 'verified':
        return MosqueStatus.verified;
      case 'flagged':
        return MosqueStatus.flagged;
      default:
        return MosqueStatus.unverified;
    }
  }

  static double calculateDistanceMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadius = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  factory MosqueModel.fromFirestore(
    DocumentSnapshot doc, {
    double? userLat,
    double? userLng,
  }) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final lat = (data['latitude'] as num?)?.toDouble() ?? 29.9600;
    final lng = (data['longitude'] as num?)?.toDouble() ?? 31.2500;
    final computedDistance = (userLat != null && userLng != null)
        ? calculateDistanceMeters(userLat, userLng, lat, lng)
        : (data['distance'] as num?)?.toDouble() ?? 250.0;

    return MosqueModel(
      id: doc.id,
      nameAr: data['nameAr'] as String? ?? '',
      nameEn: data['nameEn'] as String? ?? (data['nameAr'] as String? ?? ''),
      neighborhood: data['neighborhood'] as String? ?? '',
      address: data['address'] as String? ?? '',
      distance: computedDistance,
      latitude: lat,
      longitude: lng,
      status: _parseStatus(data['status'] as String?),
      source: doc.id.startsWith('osm_')
          ? MosqueSource.mapPlace
          : MosqueSource.appCommunity,
      facilities:
          MosqueFacilities.fromMap(data['facilities'] as Map<String, dynamic>?),
      prayerTimes:
          PrayerTimes.fromMap(data['prayerTimes'] as Map<String, dynamic>?),
      iqamaTimes:
          IqamaTimes.fromMap(data['iqamaTimes'] as Map<String, dynamic>?),
      description: data['description'] as String?,
      phone: data['phone'] as String?,
      communityConfirmations:
          (data['communityConfirmations'] as num?)?.toInt() ?? 0,
      negativeReportsCount:
          (data['negativeReportsCount'] as num?)?.toInt() ?? 0,
      positiveReviewsCount:
          (data['positiveReviewsCount'] as num?)?.toInt() ?? 0,
      negativeReviewsCount:
          (data['negativeReviewsCount'] as num?)?.toInt() ?? 0,
      photoBase64: data['photoBase64'] as String?,
      addedByUid: data['addedByUid'] as String?,
      addedByName: data['addedByName'] as String?,
      lastVerified: data['lastVerified'] is Timestamp
          ? (data['lastVerified'] as Timestamp).toDate()
          : null,
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toFirestore({required String uid}) {
    return {
      'id': id,
      'nameAr': nameAr,
      'nameEn': nameEn,
      'neighborhood': neighborhood,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'status': status.name,
      'facilities': facilities.toMap(),
      'prayerTimes': prayerTimes.toMap(),
      'iqamaTimes': iqamaTimes.toMap(),
      if (description != null) 'description': description,
      if (phone != null) 'phone': phone,
      'communityConfirmations': communityConfirmations,
      'negativeReportsCount': negativeReportsCount,
      'positiveReviewsCount': positiveReviewsCount,
      'negativeReviewsCount': negativeReviewsCount,
      if (photoBase64 != null) 'photoBase64': photoBase64,
      'addedByUid': uid,
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime.now()),
      if (lastVerified != null)
        'lastVerified': Timestamp.fromDate(lastVerified!),
    };
  }

  Map<String, dynamic> toCacheJson() {
    return {
      'id': id,
      'nameAr': nameAr,
      'nameEn': nameEn,
      'neighborhood': neighborhood,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'status': status.name,
      'source': source.name,
      'facilities': facilities.toMap(),
      'prayerTimes': prayerTimes.toMap(),
      'iqamaTimes': iqamaTimes.toMap(),
      if (description != null) 'description': description,
      if (phone != null) 'phone': phone,
      'communityConfirmations': communityConfirmations,
      'negativeReportsCount': negativeReportsCount,
      'positiveReviewsCount': positiveReviewsCount,
      'negativeReviewsCount': negativeReviewsCount,
    };
  }

  factory MosqueModel.fromCacheJson(
    Map<String, dynamic> data, {
    required double userLat,
    required double userLng,
  }) {
    final lat = (data['latitude'] as num?)?.toDouble() ?? 29.9600;
    final lng = (data['longitude'] as num?)?.toDouble() ?? 31.2500;
    final id = data['id'] as String? ?? '';
    return MosqueModel(
      id: id,
      nameAr: data['nameAr'] as String? ?? '',
      nameEn: data['nameEn'] as String? ?? '',
      neighborhood: data['neighborhood'] as String? ?? '',
      address: data['address'] as String? ?? '',
      distance: calculateDistanceMeters(userLat, userLng, lat, lng),
      latitude: lat,
      longitude: lng,
      status: _parseStatus(data['status'] as String?),
      source: data['source'] == 'mapPlace' || id.startsWith('osm_')
          ? MosqueSource.mapPlace
          : MosqueSource.appCommunity,
      facilities:
          MosqueFacilities.fromMap(data['facilities'] as Map<String, dynamic>?),
      prayerTimes:
          PrayerTimes.fromMap(data['prayerTimes'] as Map<String, dynamic>?),
      iqamaTimes:
          IqamaTimes.fromMap(data['iqamaTimes'] as Map<String, dynamic>?),
      description: data['description'] as String?,
      phone: data['phone'] as String?,
      communityConfirmations:
          (data['communityConfirmations'] as num?)?.toInt() ?? 0,
      negativeReportsCount:
          (data['negativeReportsCount'] as num?)?.toInt() ?? 0,
      positiveReviewsCount:
          (data['positiveReviewsCount'] as num?)?.toInt() ?? 0,
      negativeReviewsCount:
          (data['negativeReviewsCount'] as num?)?.toInt() ?? 0,
    );
  }
}
