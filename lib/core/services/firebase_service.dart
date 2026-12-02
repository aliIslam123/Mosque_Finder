// lib/core/services/firebase_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseService {
  static bool _initialized = false;
  static bool _available = false;

  static bool get isAvailable => _available;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await Firebase.initializeApp();
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) {
        await auth.signInAnonymously();
      }
      _available = true;
    } catch (e) {
      debugPrint('Firebase initialization skipped or offline: $e');
      _available = false;
    }
  }

  static Future<String?> ensureUid() async {
    if (!_available) return null;
    try {
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) {
        await auth.signInAnonymously();
      }
      return auth.currentUser?.uid;
    } catch (e) {
      debugPrint('Firebase anonymous sign-in error: $e');
      return null;
    }
  }

  static FirebaseFirestore get db => FirebaseFirestore.instance;
}
