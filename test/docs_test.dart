import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('docs/API.md lists every call the app makes', () {
    String same(String p) => p.replaceAll(RegExp(r'\$\w+|\{\w+\}'), '#');
    final doc = File('docs/API.md').readAsStringSync();
    final listed = {for (final m in RegExp(r'`(GET|POST|PUT|PATCH|DELETE) (/[^`\s]*)`').allMatches(doc)) '${m[1]} ${same(m[2]!)}'};
    const verbs = {'get': 'GET', 'post': 'POST', 'put': 'PUT', 'patch': 'PATCH', 'delete': 'DELETE', 'upload': 'POST', 'putBytes': 'PUT'};
    final used = {for (final m in RegExp(r"_a\.(\w+)\('(/[^']*)'").allMatches(File('lib/data/repositories.dart').readAsStringSync())) '${verbs[m[1]]} ${same(m[2]!)}'};
    expect(used.length, greaterThan(70));
    expect(used.difference(listed), isEmpty);
  });
}
