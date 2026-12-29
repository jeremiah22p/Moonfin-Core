import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/ui/navigation/back_chain.dart';
import 'package:moonfin/ui/navigation/menu_pages.dart';

void main() {
  test('only places in the menu count as menu pages', () {
    expect(MenuPages.isMenuRoute('/favorites'), isTrue);
    expect(MenuPages.isMenuRoute('/genres'), isTrue);
    expect(MenuPages.isMenuRoute('/library/abc?serverId=x'), isTrue);
    expect(MenuPages.isMenuRoute('/item/abc'), isFalse);
    expect(MenuPages.isMenuRoute('/admin'), isFalse);
    expect(MenuPages.isMenuRoute('/setup'), isFalse);
  });

  test('Back from a menu page goes Home, and from Home leaves', () {
    const menuPage = BackState(isTV: true, stackless: true);
    const home = BackState(isTV: true);
    const press = BackPress.popRoute();
    expect(nextBackStep(menuPage, press), BackStep.leaveStacklessPage);
    expect(nextBackStep(home, press), BackStep.leaveApp);
  });
}
