import 'package:captain/src/core/captain_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Position point(double latitude) => Position(latitude: latitude, longitude: 77.7172,
    timestamp: DateTime.now(), accuracy: 10, altitude: 0, altitudeAccuracy: 0,
    heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('navigation shares GPS and reuses only a recent nearby route for the same stop', () async {
    final api = CaptainApi.instance;
    api.token = 'route-session';
    final paths = <String>[];
    try {
      await http.runWithClient(() async {
        await api.drivingRoute('route-order', position: point(11.341));
        await api.drivingRoute('route-order', position: point(11.34101));
        expect(paths, ['/api/v1/captain/location', '/api/v1/orders/route-order/route?stop=pickup']);
        await api.drivingRoute('route-order', position: point(11.351));
        expect(paths.length, 4);
        await api.drivingRoute('route-order', pickup: false, position: point(11.351));
        expect(paths.last, endsWith('stop=delivery'));
        api.token = 'different-session';
        await api.drivingRoute('route-order', pickup: false, position: point(11.351));
        expect(paths.length, 8);
      }, () => MockClient((request) async {
        paths.add('${request.url.path}${request.url.hasQuery ? '?${request.url.query}' : ''}');
        return http.Response(request.method == 'PUT' ? '{}' :
            '{"encodedPolyline":"test","distanceMeters":1000,"durationSeconds":120}', 200);
      }));
    } finally {
      api.token = null;
      api.currentPosition.value = null;
    }
  });
}
