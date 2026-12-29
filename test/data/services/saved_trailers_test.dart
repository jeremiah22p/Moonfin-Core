import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/data/services/saved_trailers.dart';

void main() {
  String? url(Map<String, dynamic> trailer, {String base = 'http://s:8096'}) =>
      SavedTrailers.fileUrl(
        trailer,
        baseUrl: base,
        tokenParam: 'ApiKey',
        token: 't',
      );

  test('points at the file itself', () {
    expect(
      url({
        'Id': 'a',
        'MediaSources': [
          {'Id': 'm', 'Container': 'mov,mp4,m4a'},
        ],
      }),
      'http://s:8096/Videos/a/stream.mov?Static=true&MediaSourceId=m&ApiKey=t',
    );
  });

  test('takes the container from the file name when it has no source', () {
    expect(
      url({'Id': 'a', 'Path': '/data/x/trailers/trailer.mp4'}, base: 'http://s/jf/'),
      'http://s/jf/Videos/a/stream.mp4?Static=true&ApiKey=t',
    );
  });

  test('gives up without an id or a server', () {
    expect(url({}), isNull);
    expect(url({'Id': 'a'}, base: ''), isNull);
  });
}
