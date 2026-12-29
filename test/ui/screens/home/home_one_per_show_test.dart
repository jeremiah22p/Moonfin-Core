import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/data/models/aggregated_item.dart';
import 'package:moonfin/ui/screens/home/home_view_model.dart';

AggregatedItem episode(
  String id, {
  String? show,
  String lastPlayed = '2026-12-01T00:00:00Z',
  int position = 0,
}) => AggregatedItem(
  id: id,
  serverId: 's1',
  rawData: {
    'Name': id,
    'SeriesId': ?show,
    'UserData': {
      'LastPlayedDate': lastPlayed,
      'PlaybackPositionTicks': position,
    },
  },
);

void main() {
  List<String> kept(List<AggregatedItem> items) =>
      HomeViewModel.onePerShow(items).map((i) => i.id).toList();

  test('a show keeps the episode played last', () {
    expect(
      kept([
        episode('old', show: 'a', lastPlayed: '2026-11-01T00:00:00Z'),
        episode('b1', show: 'b'),
        episode('new', show: 'a'),
      ]),
      ['new', 'b1'],
    );
  });

  test('a started episode wins over the next one', () {
    expect(
      kept([episode('next', show: 'a'), episode('half', show: 'a', position: 9)]),
      ['half'],
    );
  });

  test('movies are never folded together', () {
    expect(kept([episode('m1'), episode('m2')]), ['m1', 'm2']);
  });
}
