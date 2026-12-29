import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/data/viewmodels/rows_page_view_model.dart';
import 'package:moonfin/ui/util/dusk_labels.dart';

void main() {
  test('a library page ends with everything in it', () {
    final rows = RowsPageQuery.library('lib-1', 'Anime');
    expect(rows.map((r) => r.parentId).toSet(), {'lib-1'});
    expect(rows.map((r) => r.id).toSet(), hasLength(rows.length));
    expect(rows.last.title, 'All Anime');
    expect(rows.last.pages, isTrue);
  });

  test('Night Shelf has one list with everything saved to it', () {
    final list = RowsPageQuery.mine().single;
    expect(list.title, DuskLabels.list);
    expect(list.favorites && list.pages, isTrue);
    expect(list.types, containsAll(['Series', 'Movie', 'Episode']));
  });
}
