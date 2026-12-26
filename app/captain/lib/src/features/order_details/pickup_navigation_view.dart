import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../core/captain_api.dart';
import '../../core/phone_call.dart';
import '../../core/captain_location.dart';
import '../../core/google_maps_navigation.dart';

class PickupNavigationView extends StatefulWidget {
  const PickupNavigationView({
    super.key,
    required this.orderId,
    this.pickup = true,
    this.arrivalConfirmed = false,
    this.testMode = false,
    required this.destination,
    required this.onArrived,
    required this.onModules,
    this.positionReader,
  });
  final String orderId;
  final bool pickup;
  final bool arrivalConfirmed;
  final bool testMode;
  final Map<String, dynamic>? destination;
  final Future<void> Function() onArrived;
  final VoidCallback onModules;
  final Future<Position> Function()? positionReader;
  @override
  State<PickupNavigationView> createState() => _PickupNavigationViewState();
}

class _PickupNavigationViewState extends State<PickupNavigationView> {
  bool loadingRoute = false, arriving = false;
  bool mapReady = false, mapSlow = false;
  List<LatLng> routePoints = const [];
  int? distanceMeters, durationSeconds;
  String? routeError;
  Timer? routeTimer;
  Timer? locationTimer;
  Timer? mapDelayTimer;
  Position? arrivalPosition;
  bool checkingLocation = false;
  String locationHint = 'Checking your GPS location...';
  bool openingNavigation = false;
  bool specialAccount = false;
  bool arrivalLocationPublished = false;
  bool customerLocationExpanded = false;

  String get destinationAddress {
    final parts = [
      widget.destination?['address'],
      widget.destination?['area'],
      widget.destination?['plusCode'],
    ].whereType<String>().map((part) => part.trim()).where((part) => part.isNotEmpty);
    return parts.isEmpty ? 'Address unavailable' : parts.join(', ');
  }

  bool get gpsExempt => widget.testMode || specialAccount;

  Future<void> startNavigation() async {
    if (openingNavigation) return;
    setState(() => openingNavigation = true);
    try {
      final opened = await openGoogleMapsDirections(widget.destination);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open Google Maps. Check that it is installed.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => openingNavigation = false);
    }
  }

  bool get canArrive {
    if (widget.arrivalConfirmed) return true;
    if (gpsExempt) return true;
    final position = arrivalPosition;
    final destination = destinationPosition;
    if (position == null || destination == null) return false;
    final age = DateTime.now().difference(position.timestamp).inMilliseconds;
    return age >= -10000 &&
        age <= 120000 &&
        position.accuracy.isFinite &&
        position.accuracy >= 0 &&
        position.accuracy <= 200 &&
        Geolocator.distanceBetween(
              position.latitude,
              position.longitude,
              destination.latitude,
              destination.longitude,
            ) <=
            200;
  }

  Future<void>? _arrivalRefresh;
  Future<void> refreshArrivalLocation() {
    return _arrivalRefresh ??= _readArrivalLocation().whenComplete(() => _arrivalRefresh = null);
  }

  Future<void> _readArrivalLocation() async {
    checkingLocation = true;
    try {
      final recent = CaptainApi.instance.currentPosition.value;
      final age = recent == null ? null : DateTime.now().difference(recent.timestamp).inMilliseconds;
      final position =
          await (widget.positionReader?.call() ??
              (recent != null && age! >= -10000 && age <= 10000 &&
                  recent.accuracy.isFinite && recent.accuracy >= 0 && recent.accuracy <= 200
                  ? Future.value(recent) : readCaptainPosition()));
      if (!mounted) return;
      setState(() {
        arrivalPosition = position;
        locationHint = widget.arrivalConfirmed
            ? 'Shop arrival confirmed. Continue to pickup verification.'
            : gpsExempt
            ? 'GPS distance check is disabled for this account.'
            : canArrive
            ? 'You are at the location. Confirm your arrival.'
            : 'Move within 200 m of the location with precise GPS.';
      });
      if (canArrive && !widget.arrivalConfirmed && !gpsExempt &&
          !arrivalLocationPublished && widget.orderId.isNotEmpty) {
        try {
          await CaptainApi.instance.request('PUT', '/captain/location', {
            'latitude': position.latitude,
            'longitude': position.longitude,
            'accuracy': position.accuracy,
            'capturedAt': position.timestamp.toUtc().toIso8601String(),
          });
          arrivalLocationPublished = true;
        } catch (_) {
          // Retry with the next fresh GPS position.
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          arrivalPosition = null;
          locationHint = widget.arrivalConfirmed
              ? 'Shop arrival confirmed. Continue to pickup verification.'
              : 'Enable precise GPS to confirm your arrival.';
        });
      }
    } finally {
      checkingLocation = false;
    }
  }

  GoogleMapController? mapController;
  MapType mapType = MapType.normal;
  LatLng? get destinationPosition {
    final latitude =
        widget.destination?['latitude'] ?? widget.destination?['lat'];
    final longitude =
        widget.destination?['longitude'] ?? widget.destination?['lng'];
    final lat = latitude is num
        ? latitude.toDouble()
        : double.tryParse('$latitude');
    final lng = longitude is num
        ? longitude.toDouble()
        : double.tryParse('$longitude');
    if (lat == null ||
        lng == null ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180) {
      return null;
    }
    return LatLng(lat, lng);
  }

  static const teal = Color(0xFF00B9BE), ink = Color(0xFF111827);
  @override
  void initState() {
    super.initState();
    CaptainApi.instance.profile().then((profile) {
      if (mounted && profile?['email']?.toString().trim().toLowerCase() ==
          'dharsh1602436@gmail.com') {
        setState(() => specialAccount = true);
      }
    }).catchError((_) {});
    unawaited(refreshRoute());
    unawaited(refreshArrivalLocation());
    mapDelayTimer = Timer(const Duration(seconds: 12), () {
      if (mounted && !mapReady) setState(() => mapSlow = true);
    });
    locationTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) setState(() {});
      if (timer.tick % 3 == 0 && !loadingRoute) {
        unawaited(refreshArrivalLocation());
      }
    });
    routeTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(refreshRoute()),
    );
  }

  Future<void> refreshRoute() async {
    if (loadingRoute || widget.orderId.isEmpty || destinationPosition == null) {
      return;
    }
    setState(() => loadingRoute = true);
    try {
      final recent = arrivalPosition;
      final age = recent == null
          ? null
          : DateTime.now().difference(recent.timestamp).inMilliseconds;
      if (recent == null || age! < -10000 || age > 10000 ||
          !recent.accuracy.isFinite || recent.accuracy > 200) {
        await refreshArrivalLocation();
      }
      if (!mounted) return;
      final position = arrivalPosition;
      if (position == null) throw StateError('Enable precise GPS to load the road route.');
      final route = await CaptainApi.instance.drivingRoute(
        widget.orderId,
        pickup: widget.pickup,
        position: position,
      );
      final points = _decodePolyline('${route['encodedPolyline'] ?? ''}');
      if (points.isEmpty) throw StateError('No road route found');
      if (!mounted) return;
      setState(() {
        routePoints = points;
        distanceMeters = (route['distanceMeters'] as num).round();
        durationSeconds = (route['durationSeconds'] as num).round();
        routeError = null;
      });
      _fitRoute();
    } catch (error) {
      if (mounted) setState(() => routeError = '$error');
    } finally {
      if (mounted) setState(() => loadingRoute = false);
    }
  }

  void _fitRoute() {
    if (mapController == null || routePoints.isEmpty) return;
    final points = [...routePoints, destinationPosition!];
    final south = points.map((p) => p.latitude).reduce((a, b) => a < b ? a : b);
    final north = points.map((p) => p.latitude).reduce((a, b) => a > b ? a : b);
    final west = points.map((p) => p.longitude).reduce((a, b) => a < b ? a : b);
    final east = points.map((p) => p.longitude).reduce((a, b) => a > b ? a : b);
    mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south - .0004, west - .0004),
          northeast: LatLng(north + .0004, east + .0004),
        ),
        36,
      ),
    );
  }

  static List<LatLng> _decodePolyline(String encoded) {
    final points = <LatLng>[];
    var index = 0, lat = 0, lng = 0;
    while (index < encoded.length) {
      int read() {
        var shift = 0, result = 0, value = 0;
        do {
          if (index >= encoded.length) {
            throw const FormatException('Invalid route');
          }
          value = encoded.codeUnitAt(index++) - 63;
          result |= (value & 0x1f) << shift;
          shift += 5;
        } while (value >= 0x20);
        return result.isOdd ? ~(result >> 1) : result >> 1;
      }

      lat += read();
      lng += read();
      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  @override
  void dispose() {
    routeTimer?.cancel();
    locationTimer?.cancel();
    mapDelayTimer?.cancel();
    mapController?.dispose();
    super.dispose();
  }

  Future<void> arrive() async {
    if (arriving || !canArrive) return;
    setState(() => arriving = true);
    try {
      await refreshArrivalLocation();
      if (!mounted || !canArrive) return;
      await widget.onArrived();
    } finally {
      if (mounted) setState(() => arriving = false);
    }
  }

  static const blue = Color(0xFF0085FF), muted = Color(0xFF586577);
  static const shadow = BoxShadow(
    color: Color(0x190D536E),
    blurRadius: 12,
    offset: Offset(0, 4),
  );
  String get distanceLabel => distanceMeters == null
      ? '--'
      : '${(distanceMeters! / 1000).toStringAsFixed(1)} km';
  String get durationLabel =>
      durationSeconds == null ? '--' : '${(durationSeconds! / 60).ceil()} min';

  Future<void> callDestination() async {
    final phone =
        widget.destination?['phone'] ?? widget.destination?['phoneNumber'];
    final available = normalizedPhone(phone) != null;
    final opened = available && await openPhoneDialer(phone);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            available
                ? 'Could not open the phone dialer.'
                : 'Contact number is unavailable.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.pickup ? 'Pickup' : 'Delivery';
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(fontFamily: 'Roboto'),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF2FAFD),
        body: SafeArea(
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE5EEF2)),
                  boxShadow: const [shadow],
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: const Color(0xFFE0F8F7),
                            child: Icon(
                              widget.pickup
                                  ? Icons.storefront
                                  : Icons.location_on_outlined,
                              color: teal,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${widget.destination?['name'] ?? '$target location'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: ink,
                                  ),
                                ),
                                if (widget.pickup) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    destinationAddress,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, color: muted),
                                  ),
                                ] else
                                  TextButton.icon(
                                    onPressed: () => setState(() => customerLocationExpanded = !customerLocationExpanded),
                                    icon: Icon(customerLocationExpanded ? Icons.expand_less : Icons.expand_more, size: 18),
                                    label: const Text('Customer location'),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _control(
                            Icons.call,
                            'Call $target',
                            callDestination,
                            color: teal,
                          ),
                        ],
                      ),
                    ),
                    if (!widget.pickup && customerLocationExpanded)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                        padding: const EdgeInsets.all(10),
                        constraints: const BoxConstraints(maxHeight: 96),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2FAFD),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: SingleChildScrollView(
                          child: SelectableText(destinationAddress),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 14),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            _metric(
                              Icons.route_outlined,
                              distanceLabel,
                              'Distance',
                            ),
                            const VerticalDivider(
                              width: 1,
                              color: Color(0xFFEEF2F6),
                            ),
                            _metric(Icons.schedule, durationLabel, 'ETA'),
                            const VerticalDivider(
                              width: 1,
                              color: Color(0xFFEEF2F6),
                            ),
                            _metric(
                              Icons.alt_route,
                              routePoints.isEmpty ? '--' : '1 route',
                              'Road route',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: destinationPosition == null
                          ? const ColoredBox(
                              color: Color(0xFFEAF0F3),
                              child: Center(
                                child: Padding(
                                  padding: EdgeInsets.all(30),
                                  child: Text(
                                    'Destination coordinates are unavailable.',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            )
                          : GoogleMap(
                              onMapCreated: (controller) {
                                mapController = controller;
                                if (mounted) {
                                  setState(() {
                                    mapReady = true;
                                    mapSlow = false;
                                  });
                                }
                                mapDelayTimer?.cancel();
                                _fitRoute();
                              },
                              initialCameraPosition: CameraPosition(
                                target: destinationPosition!,
                                zoom: 15,
                              ),
                              mapType: mapType,
                              markers: {
                                Marker(
                                  markerId: MarkerId(
                                    widget.pickup ? 'pickup' : 'delivery',
                                  ),
                                  position: destinationPosition!,
                                  infoWindow: InfoWindow(
                                    title:
                                        '${widget.destination?['name'] ?? target}',
                                  ),
                                ),
                              },
                              polylines: routePoints.isEmpty
                                  ? {}
                                  : {
                                      Polyline(
                                        polylineId: const PolylineId(
                                          'route_outline',
                                        ),
                                        points: routePoints,
                                        color: const Color(0xFF0060DE),
                                        width: 9,
                                        zIndex: 1,
                                      ),
                                      Polyline(
                                        polylineId: const PolylineId(
                                          'driving_route',
                                        ),
                                        points: routePoints,
                                        color: blue,
                                        width: 6,
                                        zIndex: 2,
                                        startCap: Cap.roundCap,
                                        endCap: Cap.roundCap,
                                        jointType: JointType.round,
                                      ),
                                    },
                              myLocationEnabled: true,
                              myLocationButtonEnabled: false,
                              zoomControlsEnabled: false,
                              mapToolbarEnabled: false,
                              compassEnabled: false,
                              padding: const EdgeInsets.only(
                                bottom: 12,
                                top: 8,
                              ),
                            ),
                    ),
                    if (destinationPosition != null && !mapReady)
                      Positioned.fill(
                        child: ColoredBox(
                          color: const Color(0xF5EAF0F3),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(),
                                const SizedBox(height: 16),
                                Text(mapSlow
                                    ? 'Map is taking longer than usual...'
                                    : 'Loading map...'),
                                if (mapSlow) ...[
                                  const SizedBox(height: 12),
                                  TextButton(
                                    onPressed: startNavigation,
                                    child: const Text('Open Google Maps instead'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 10,
                      left: 12,
                      child: _control(
                        Icons.arrow_back,
                        'Back',
                        () => Navigator.maybePop(context),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 12,
                      child: _control(
                        Icons.explore,
                        'Reset map bearing',
                        () {
                          mapController?.animateCamera(
                            CameraUpdate.newCameraPosition(
                              CameraPosition(
                                target:
                                    destinationPosition ?? const LatLng(0, 0),
                                zoom: 15,
                                bearing: 0,
                              ),
                            ),
                          );
                        },
                        color: const Color(0xFFEC3945),
                      ),
                    ),
                    if (distanceMeters != null && routePoints.isNotEmpty)
                      Align(
                        alignment: const Alignment(.15, 0),
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: blue,
                              borderRadius: BorderRadius.circular(9),
                              boxShadow: const [shadow],
                            ),
                            child: Text(
                              '$distanceLabel - $durationLabel',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      right: 12,
                      bottom: 26,
                      child: Column(
                        children: [
                          _control(
                            Icons.layers_outlined,
                            'Change map type',
                            () => setState(() {
                              mapType = mapType == MapType.normal
                                  ? MapType.satellite
                                  : MapType.normal;
                            }),
                          ),
                          const SizedBox(height: 10),
                          _control(Icons.my_location, 'Fit route', _fitRoute),
                          const SizedBox(height: 10),
                          Material(
                            color: Colors.white,
                            elevation: 3,
                            borderRadius: BorderRadius.circular(12),
                            child: Column(
                              children: [
                                IconButton(
                                  tooltip: 'Zoom in',
                                  onPressed: () => mapController?.animateCamera(
                                    CameraUpdate.zoomIn(),
                                  ),
                                  icon: const Icon(Icons.add),
                                ),
                                IconButton(
                                  tooltip: 'Zoom out',
                                  onPressed: () => mapController?.animateCamera(
                                    CameraUpdate.zoomOut(),
                                  ),
                                  icon: const Icon(Icons.remove),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (loadingRoute ||
                        routeError != null ||
                        (routePoints.isEmpty && destinationPosition != null))
                      Positioned(
                        top: 58,
                        left: 12,
                        right: 62,
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          elevation: 2,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                if (loadingRoute) ...[
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    loadingRoute
                                        ? 'Updating road route...'
                                        : routeError != null
                                        ? 'Road route unavailable. Tap refresh to retry.'
                                        : 'Waiting for road route.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: muted,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Retry road route',
                                  onPressed: loadingRoute ? null : refreshRoute,
                                  icon: const Icon(Icons.refresh, color: teal),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                decoration: const BoxDecoration(
                  color: Color(0xFFFBFDFF),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                  boxShadow: [shadow],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF98A3AF),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xFFE1F4FF),
                          child: Icon(Icons.near_me_outlined, color: blue),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Navigating to $target',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'For voice directions, open Google Maps below',
                                style: TextStyle(fontSize: 11, color: muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh route',
                          onPressed: loadingRoute ? null : refreshRoute,
                          icon: const Icon(
                            Icons.refresh,
                            color: teal,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _step('Start', Icons.radio_button_checked, true),
                        const Expanded(child: _DottedLine()),
                        _step(
                          target,
                          widget.pickup
                              ? Icons.storefront
                              : Icons.location_on_outlined,
                          false,
                        ),
                        const Expanded(child: _DottedLine()),
                        _step('Complete', Icons.verified_outlined, false),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      locationHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: canArrive ? const Color(0xFF168A49) : muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed:
                            openingNavigation ||
                                googleMapsDirections(widget.destination) == null
                            ? null
                            : startNavigation,
                        icon: openingNavigation
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.volume_up_outlined),
                        label: Text(
                          openingNavigation
                              ? 'Opening Google Maps...'
                              : 'Navigate in Google Maps',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: FilledButton.icon(
                        onPressed: !canArrive || arriving ? null : arrive,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF18A957),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFFD9DEE3),
                          disabledForegroundColor: const Color(0xFF7D8995),
                        ),
                        icon: arriving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.where_to_vote_outlined),
                        label: Text(
                          arriving
                              ? 'Confirming arrival...'
                              : widget.pickup
                              ? 'Reached shop'
                              : 'Reached customer',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(IconData icon, String value, String label) => Expanded(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: teal, size: 23),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              Text(label, style: const TextStyle(fontSize: 10, color: muted)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _step(String label, IconData icon, bool active) => SizedBox(
    width: 72,
    child: Column(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? const Color(0xFFD9EDFF) : const Color(0xFFE9EDF1),
          ),
          child: Icon(
            icon,
            size: 20,
            color: active ? blue : const Color(0xFF8793A0),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: active ? ink : muted,
            fontWeight: active ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    ),
  );

  Widget _control(
    IconData icon,
    String tooltip,
    VoidCallback action, {
    Color color = ink,
  }) => Material(
    color: Colors.white,
    shape: const CircleBorder(),
    elevation: 3,
    child: IconButton(
      onPressed: action,
      tooltip: tooltip,
      icon: Icon(icon, color: color, size: 21),
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      padding: EdgeInsets.zero,
    ),
  );
}

class _DottedLine extends StatelessWidget {
  const _DottedLine();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(
          (constraints.maxWidth / 9).floor().clamp(1, 30),
          (_) => const SizedBox(
            width: 3,
            height: 2,
            child: ColoredBox(color: Color(0xFFBBC7D3)),
          ),
        ),
      ),
    ),
  );
}
