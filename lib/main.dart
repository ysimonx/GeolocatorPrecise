import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'services/geolocator_service.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Geolocator Precise',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const GeolocatorPage(),
    );
  }
}

class GeolocatorPage extends StatefulWidget {
  const GeolocatorPage({super.key});

  @override
  State<GeolocatorPage> createState() => _GeolocatorPageState();
}

class _GeolocatorPageState extends State<GeolocatorPage> {
  GeolocationService? _geoService;
  Position? _currentPosition;
  String _statusMessage = 'Prêt à démarrer';
  bool _isTracking = false;
  final List<String> _positionHistory = [];

  @override
  void initState() {
    super.initState();
    _initGeoService();
  }

  void _initGeoService() {
    _geoService = GeolocationService(
      onPositionChanged: (Position? position) {
        setState(() {
          _currentPosition = position;
          if (position != null) {
            _addToHistory(
              'Lat: ${position.latitude.toStringAsFixed(6)}, '
              'Lon: ${position.longitude.toStringAsFixed(6)}, '
              'Précision: ${position.accuracy.toStringAsFixed(1)}m',
            );
          }
        });
      },
      onMessage: (String? msg) {
        setState(() {
          _statusMessage = msg ?? 'Message';
        });
        if (msg != null) {
          _addToHistory(msg);
        }
      },
    );
  }

  void _addToHistory(String message) {
    setState(() {
      _positionHistory.insert(0, '${DateTime.now().toString().substring(11, 19)} - $message');
      if (_positionHistory.length > 50) {
        _positionHistory.removeLast();
      }
    });
  }

  Future<void> _startTracking() async {
    setState(() {
      _statusMessage = 'Démarrage du tracking...';
      _isTracking = true;
    });
    await _geoService?.startTracking();
  }

  void _stopTracking() {
    _geoService?.stopTracking();
    setState(() {
      _statusMessage = 'Tracking arrêté';
      _isTracking = false;
    });
    _addToHistory('Tracking arrêté');
  }

  @override
  void dispose() {
    _geoService?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Geolocator Precise'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Card
            Card(
              color: _isTracking ? Colors.green.shade50 : Colors.grey.shade100,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Text(
                      _isTracking ? '🟢 Tracking actif' : '🔴 Tracking inactif',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _statusMessage,
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Current Position Card
            if (_currentPosition != null)
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Position actuelle',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      _buildInfoRow('Latitude', _currentPosition!.latitude.toStringAsFixed(6)),
                      _buildInfoRow('Longitude', _currentPosition!.longitude.toStringAsFixed(6)),
                      _buildInfoRow('Altitude', '${_currentPosition!.altitude.toStringAsFixed(1)}m'),
                      _buildInfoRow('Précision', '${_currentPosition!.accuracy.toStringAsFixed(1)}m'),
                      _buildInfoRow('Vitesse', '${_currentPosition!.speed.toStringAsFixed(1)} m/s'),
                      _buildInfoRow('Cap', '${_currentPosition!.heading.toStringAsFixed(0)}°'),
                      _buildInfoRow(
                        'Timestamp',
                        _currentPosition!.timestamp.toString().substring(11, 19),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),

            // Control Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isTracking ? null : _startTracking,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Démarrer'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isTracking ? _stopTracking : null,
                    icon: const Icon(Icons.stop),
                    label: const Text('Arrêter'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // History
            Text(
              'Historique',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: _positionHistory.isEmpty
                    ? const Center(
                        child: Text('Aucune position enregistrée'),
                      )
                    : ListView.builder(
                        itemCount: _positionHistory.length,
                        itemBuilder: (context, index) {
                          return ListTile(
                            dense: true,
                            title: Text(
                              _positionHistory[index],
                              style: const TextStyle(fontSize: 12),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label:',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(value),
        ],
      ),
    );
  }
}
