import 'dart:async';
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../utils/logger.dart';

class GeolocationService {
  Position? _currentPosition;
  StreamSubscription<Position>? _streamSubscription;
  late LocationSettings locationSettings;
  final Function(Position? position) onPositionChanged;
  final Function(String? msg) onMessage;

  GeolocationService({
    required this.onPositionChanged,
    required this.onMessage,
  });

  /// Demander toutes les permissions nécessaires
  ///
  /// Sur Android, nécessite d'ajouter dans le AndroidManifest.xml:
  /// ```xml
  /// <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
  /// <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
  /// <uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION" />
  /// <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
  /// <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION" />
  /// <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
  /// ```
  ///
  /// Sur iOS, nécessite d'ajouter dans le Info.plist:
  /// ```xml
  /// <key>NSLocationWhenInUseUsageDescription</key>
  /// <string>Cette app a besoin de votre position pour fonctionner</string>
  /// <key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
  /// <string>Cette app a besoin de votre position en arrière-plan</string>
  /// ```
  Future<bool> requestPermissions() async {
    // Permission de localisation
    // 1. Vérifier les permissions
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    // Permission de notification (Android uniquement)
    if (Platform.isAndroid) {
      await Permission.notification.isDenied.then((value) {
        if (value) {
          Permission.notification.request();
        }
      });
    }

    return true;
  }

  /// Démarrer le tracking de position en temps réel
  ///
  /// Configure les paramètres de localisation selon la plateforme
  /// et démarre un stream de positions GPS
  Future<void> startTracking() async {
    bool hasPermission = await requestPermissions();
    if (!hasPermission) {
      logger.i('❌ Permissions refusées');
      onMessage('❌ Permissions de localisation ou de notification refusées');
      return;
    }

    if (Platform.isAndroid) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0, // Déclenche une mise à jour tous les 1 mètres
        forceLocationManager:
            false, // Utilise FusedLocationProvider (recommandé)
        intervalDuration: const Duration(
          seconds: 5,
        ), // Intervalle plus raisonnable
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationText: 'Acquisition de la position GPS...',
          notificationTitle: 'Localisation active',
          enableWakeLock: true,
        ),
      );
    } else if (Platform.isIOS) {
      locationSettings = AppleSettings(
        accuracy: LocationAccuracy.best, // Plus précis que high
        activityType: ActivityType.fitness,
        distanceFilter:
            0, // 0 = désactive le filtre de distance pour avoir toutes les mises à jour
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
        timeLimit: null, // Pas de limite de temps
      );
    } else {
      locationSettings = const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
      );
    }

    logger.i('🚀 Démarrage du stream GPS...');

    _streamSubscription =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
      (Position position) {
        _currentPosition = position;
        onPositionChanged(_currentPosition);
        final age = DateTime.now().difference(position.timestamp);
        logger.i(
          '✅ Position mise à jour - Lat: ${position.latitude}, Lon: ${position.longitude} - Age: ${age.inSeconds}s - Précision: ${position.accuracy}m',
        );
      },
      onError: (error) {
        logger.e('❌ Erreur GPS: $error');
        onMessage('❌ Erreur GPS: $error');
      },
    );

    logger.i(
      '📍 Stream GPS configuré, récupération de la position initiale...',
    );

    _currentPosition = await getCurrentPosition();
    onPositionChanged(_currentPosition);

    if (_currentPosition != null) {
      logger.i(
        '✅ Position initiale obtenue: Lat: ${_currentPosition!.latitude}, Lon: ${_currentPosition!.longitude}',
      );
    } else {
      logger.e('❌ Impossible d\'obtenir la position initiale');
      onMessage('❌ Impossible d\'obtenir la position initiale');
    }
  }

  /// Obtenir la position actuelle
  ///
  /// Si une position récente (< 10 secondes) existe, elle est retournée immédiatement.
  /// Sinon, force une nouvelle acquisition GPS.
  Future<Position?> getCurrentPosition() async {
    // Si on a déjà une position récente (< 10 secondes)
    if (_currentPosition != null) {
      final age = DateTime.now().difference(_currentPosition!.timestamp);
      if (age.inSeconds < 10) {
        return _currentPosition;
      }
    }

    // Sinon, forcer une nouvelle acquisition
    try {
      bool hasPermission = await requestPermissions();
      if (!hasPermission) return null;

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );

      _currentPosition = position;
      return position;
    } catch (e) {
      logger.i('❌ Erreur getCurrentPosition: $e');
      return null;
    }
  }

  /// Arrêter le tracking de position
  void stopTracking() {
    _streamSubscription?.cancel();
    _streamSubscription = null;
  }

  /// Nettoyer les ressources
  void dispose() {
    stopTracking();
  }
}
