import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/data/viewmodels/rows_page_view_model.dart';

void main() {
  test('a library page ends with everything in it', () {
    final rows = RowsPageQuery.library('lib-1', 'Anime');
    expect(rows.map((r) => r.parentId).toSet(), {'lib-1'});
    expect(rows.map((r) => r.id).toSet(), hasLength(rows.length));
    expect(rows.last.title, 'All Anime');
    expect(rows.last.pages, isTrue);
  });

  test('every favorites row only asks for favorites', () {
    final rows = RowsPageQuery.favoriteRows();
    expect(rows.every((r) => r.favorites && r.pages), isTrue);
    expect(rows.first.types, ['Series']);
  });
}
