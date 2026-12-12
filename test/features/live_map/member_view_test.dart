import 'package:convoyapp/core/utils/geo.dart';
import 'package:convoyapp/domain/entities/live.dart';
import 'package:convoyapp/features/live_map/map_camera.dart';
import 'package:convoyapp/features/live_map/member_view.dart';
import 'package:convoyapp/l10n/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const me = LiveMember(userId: 'me', name: 'Me', status: PresenceStatus.online, position: GeoPoint(18.50, 73.80));
  const near = LiveMember(
      userId: 'near', name: 'Near', status: PresenceStatus.online, position: GeoPoint(18.505, 73.80), speed: 16.67);
  const far = LiveMember(userId: 'far', name: 'Far', status: PresenceStatus.stale, position: GeoPoint(18.60, 73.80));
  const nowhere = LiveMember(userId: 'nowhere', name: 'Aaa', status: PresenceStatus.offline);

  test('me first, then nearest, riders without position last', () {
    final views = MemberView.build([far, nowhere, near, me], 'me');
    expect(views.map((v) => v.member.userId), ['me', 'near', 'far', 'nowhere']);
    expect(views.first.isMe, isTrue);
    expect(views.first.distanceFromMe, isNull);
    expect(views[1].distanceFromMe, closeTo(556, 5)); // 0.005 deg latitude
    expect(views[1].speedKmh, 60);
    expect(views[2].isFaded, isTrue);
    expect(views[3].distanceFromMe, isNull);
  });

  test('without my own position nobody has a distance', () {
    final views = MemberView.build([near, far], 'me');
    expect(views.every((v) => v.distanceFromMe == null), isTrue);
  });

  test('relative "last seen" texts', () {
    final l10n = AppLocalizationsEn();
    final now = DateTime.utc(2026, 12, 6, 12);
    expect(relativeAgo(l10n, null, now), 'No location yet');
    expect(relativeAgo(l10n, now.subtract(const Duration(seconds: 3)), now), 'just now');
    expect(relativeAgo(l10n, now.subtract(const Duration(seconds: 45)), now), '45 s ago');
    expect(relativeAgo(l10n, now.subtract(const Duration(minutes: 2, seconds: 10)), now), '2 min ago');
    expect(relativeAgo(l10n, now.subtract(const Duration(hours: 3)), now), '3 h ago');
  });

  group('fit-all bounds', () {
    test('nothing to show', () => expect(MapFraming.boundsOf(const []), isNull));

    test('encloses every rider', () {
      final b = MapFraming.boundsOf(const [GeoPoint(18.5, 73.8), GeoPoint(18.9, 73.1), GeoPoint(18.7, 73.4)])!;
      expect(b.southWest.latitude, 18.5);
      expect(b.northEast.latitude, 18.9);
      expect(b.southWest.longitude, 73.1);
      expect(b.northEast.longitude, 73.8);
    });

    test('a single rider gets a minimum span instead of max zoom', () {
      final b = MapFraming.boundsOf(const [GeoPoint(18.5, 73.8)])!;
      expect(b.northEast.latitude - b.southWest.latitude, closeTo(0.01, 1e-9));
      expect(b.northEast.longitude - b.southWest.longitude, closeTo(0.01, 1e-9));
    });
  });
}
