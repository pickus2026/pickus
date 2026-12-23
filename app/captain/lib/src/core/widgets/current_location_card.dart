import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../captain_api.dart';

class CurrentLocationCard extends StatefulWidget {
  const CurrentLocationCard({super.key});

  @override
  State<CurrentLocationCard> createState() => _CurrentLocationCardState();
}

class _CurrentLocationCardState extends State<CurrentLocationCard> {
  bool _busy = false;
  String _message = 'Tap to find your current location.';
  String? _address;
  String? _coordinates;
  int? _accuracy;
  Position? _addressPosition;
  DateTime? _lookupAt;
  int _lookupVersion = 0;
  bool _appSettings = false, _locationSettings = false;

  @override
  void initState() {
    super.initState();
    CaptainApi.instance.currentPosition.addListener(_positionUpdated);
    _positionUpdated();
  }

  void _positionUpdated() {
    final position = CaptainApi.instance.currentPosition.value;
    if (!mounted) return;
    if (position == null) {
      _lookupVersion++;
      _addressPosition = null;
      _lookupAt = null;
      setState(() {
        _coordinates = null;
        _accuracy = null;
        _address = null;
        _message = 'Tap to find your current location.';
      });
      return;
    }
    setState(() {
      _coordinates =
          '${position.latitude.toStringAsFixed(6)}, '
          '${position.longitude.toStringAsFixed(6)}';
      _accuracy = position.accuracy.round();
      _message =
          _address ?? 'GPS updated. Refreshes every 10 seconds while online.';
    });
    if (!_busy) _lookupAddress(position);
  }

  Future<void> _lookupAddress(Position position, {bool force = false}) async {
    if (!CaptainApi.instance.enabled) return;
    final previous = _addressPosition;
    final moved =
        previous == null ||
        Geolocator.distanceBetween(
              previous.latitude,
              previous.longitude,
              position.latitude,
              position.longitude,
            ) >=
            100;
    final elapsed = _lookupAt == null
        ? 999
        : DateTime.now().difference(_lookupAt!).inSeconds;
    if (!force &&
        elapsed <
            (_address == null
                ? 30
                : moved
                ? 30
                : 300)) {
      return;
    }
    final version = ++_lookupVersion;
    _lookupAt = DateTime.now();
    if (moved && mounted) {
      setState(() {
        _address = null;
        _message = 'Finding your address…';
      });
    }
    try {
      final result = await CaptainApi.instance.request(
        'POST',
        '/captain/location/address',
        {'latitude': position.latitude, 'longitude': position.longitude},
      );
      if (!mounted || version != _lookupVersion) return;
      setState(() {
        _addressPosition = position;
        _address = result?['address'] as String?;
        _message = _address ?? 'No street address found. GPS location saved.';
      });
    } catch (error) {
      if (!mounted || version != _lookupVersion) return;
      setState(() {
        _message =
            _address ??
            (error is CaptainApiException
                ? '${error.message}\nPrecise GPS is saved.'
                : 'Could not load the address. Tap refresh to try again.');
      });
    }
  }

  @override
  void dispose() {
    CaptainApi.instance.currentPosition.removeListener(_positionUpdated);
    super.dispose();
  }

  Future<void> _locate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _address = null;
      _appSettings = _locationSettings = false;
      _message = 'Finding your location…';
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _locationSettings = true;
        _message = 'Turn on device location, then try again.';
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        _appSettings = true;
        _message = 'Allow location access in app settings, then try again.';
        return;
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        _message = 'Location permission was not granted. Tap to try again.';
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          timeLimit: Duration(seconds: 25),
        ),
      );
      _coordinates =
          '${position.latitude.toStringAsFixed(6)}, '
          '${position.longitude.toStringAsFixed(6)}';
      _accuracy = position.accuracy.round();
      _message = 'GPS location updated.';
      if (position.accuracy > 200) {
        try {
          await CaptainApi.instance.request('DELETE', '/captain/location');
        } catch (_) {
          // The server also rejects stale or inaccurate locations for orders.
        }
        CaptainApi.instance.locationStatus.value =
            'GPS accuracy is too low for orders (need ±200 m or better).';
        _message =
            'Enable Precise location and refresh outdoors.\nOrders need accuracy within 200 m.';
        return;
      }
      await CaptainApi.instance.request('PUT', '/captain/location', {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'capturedAt': position.timestamp.toUtc().toIso8601String(),
      });
      CaptainApi.instance.currentPosition.value = position;
      CaptainApi.instance.locationStatus.value =
          'Precise location updated for nearby orders.';
      await _lookupAddress(position, force: true);
    } catch (_) {
      _message = 'Could not get your location. Check GPS and try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFCFDFF), Color(0xFFF2FAFC)],
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(
          color: Color(0x140092A4),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          const Positioned(
            right: 38,
            bottom: 6,
            width: 170,
            height: 68,
            child: IgnorePointer(
              child: CustomPaint(painter: _LocationMapPainter()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFF00ABB5),
                        size: 29,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Current Location',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111827),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _coordinates ?? 'Location not updated',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF25303C),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9FCFF),
                        border: Border.all(color: const Color(0xFFCEDDE7)),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.my_location,
                            size: 14,
                            color: Color(0xFF62717F),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Accuracy: ${_accuracy == null ? "--" : "±$_accuracy m"}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF394553),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.share_location_rounded,
                      color: Color(0xFF93A9B4),
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _message,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.25,
                          color: Color(0xFF556271),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x140092A4),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: IconButton(
                        constraints: const BoxConstraints.tightFor(
                          width: 40,
                          height: 40,
                        ),
                        iconSize: 21,
                        color: const Color(0xFF526170),
                        tooltip: 'Refresh location',
                        onPressed: _busy ? null : _locate,
                        icon: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded),
                      ),
                    ),
                  ],
                ),
                if (_address != null)
                  const Padding(
                    padding: EdgeInsets.only(left: 27, top: 3),
                    child: Text(
                      'Google Maps',
                      style: TextStyle(fontSize: 10, color: Color(0xFF7A8D98)),
                    ),
                  ),
                if (_appSettings || _locationSettings)
                  TextButton(
                    onPressed: () async {
                      if (_appSettings) {
                        await Geolocator.openAppSettings();
                      } else {
                        await Geolocator.openLocationSettings();
                      }
                    },
                    child: const Text('Open settings'),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _LocationMapPainter extends CustomPainter {
  const _LocationMapPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final area = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * .78)
      ..lineTo(size.width * .48, 8)
      ..lineTo(size.width, 8)
      ..lineTo(size.width * .75, size.height)
      ..close();
    canvas.save();
    canvas.clipPath(area);
    canvas.drawPath(area, Paint()..color = const Color(0xFFE4F0F7));
    final road = Paint()
      ..color = const Color(0xFFFAFDFF)
      ..strokeWidth = 3;
    for (final x in [40.0, 85.0, 135.0]) {
      canvas.drawLine(Offset(x, 0), Offset(x - 65, size.height), road);
    }
    canvas.drawLine(
      const Offset(12, 19),
      Offset(size.width, size.height - 6),
      road,
    );
    canvas.restore();
    final pin = Offset(size.width * .62, size.height * .43);
    canvas.drawOval(
      Rect.fromCenter(center: pin.translate(0, 19), width: 36, height: 17),
      Paint()..color = const Color(0xFFB9EBE5),
    );
    canvas.drawPath(
      Path()
        ..moveTo(pin.dx - 8, pin.dy + 5)
        ..lineTo(pin.dx, pin.dy + 18)
        ..lineTo(pin.dx + 8, pin.dy + 5)
        ..close(),
      Paint()..color = const Color(0xFF00ADB5),
    );
    canvas.drawCircle(pin, 10, Paint()..color = const Color(0xFF00ADB5));
    canvas.drawCircle(pin, 3.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
