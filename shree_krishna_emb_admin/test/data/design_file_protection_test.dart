import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';

void main() {
  const link =
      'https://firebasestorage.googleapis.com/v0/b/x/o/design_files%2Fa.dst?token=t';

  test('a saved design never contains the direct link to a paid file', () {
    const file = DesignFileRef(
      format: 'DST',
      name: 'a.dst',
      url: link,
      path: 'design_files/a.dst',
    );
    expect(file.exposesLink, isTrue);
    expect(file.toMap().containsKey('url'), isFalse);
    final reloaded = DesignFileRef.fromMap(file.toMap());
    expect(reloaded.key, 'design_files/a.dst');
    expect(reloaded.exposesLink, isFalse);
  });

  test('an old file known only by its link is not lost', () {
    const old = DesignFileRef(format: 'DST', name: 'a.dst', url: link);
    expect(DesignFileRef.fromMap(old.toMap()).key, link);
  });
}
