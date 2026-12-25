import 'package:cmark_gfm_dart/cmark_gfm_dart.dart';
import 'package:test/test.dart';

const _definitions = '\n\n[^1]: one\n\n[^2]: two\n\n[^1^]: one\n\n'
    '[^2^]: two\n\n[^a b]: words\n\n[^a\\_b]: escape\n\n[ref]: /url\n';

/// The text of the first block, with each footnote reference as `{label}`.
String _dump(CmarkNode node) {
  if (node.type == CmarkNodeType.footnoteReference) {
    return '{${node.footnoteDefLabel}}';
  }
  if (node.type == CmarkNodeType.text) return node.contentString;
  final buffer = StringBuffer();
  for (var c = node.firstChild; c != null; c = c.next) {
    buffer.write(_dump(c));
  }
  return node.type == CmarkNodeType.link ? '<$buffer>' : '$buffer';
}

void main() {
  const cases = {
    // Each reference keeps its own label.
    'A[^1][^2] b': 'A{1}{2} b',
    'A[^1^][^2^] b': 'A{1^}{2^} b',
    'A[^1][^2][^1] b': 'A{1}{2}{1} b',
    'A[^a b][^2] b': 'A{a b}{2} b',
    r'A[^a\_b][^2] b': r'A{a\_b}{2} b',
    '[A[^1][^2]](u) b': '<A{1}{2}> b',
    // A reference with nothing before it.
    '[^1] b': '{1} b',
    '[^1][^2] b': '{1}{2} b',
    '# [^1] b': '{1} b',
    '*[^1]* b': '{1} b',
    // No change.
    'A[^1] [^2] b': 'A{1} {2} b',
    'A[^1][] b': 'A{1}[] b',
    'A[^1][ref] b': 'A<^1> b',
  };
  for (final entry in cases.entries) {
    test(entry.key, () {
      for (final keepUndefined in [false, true]) {
        final parser = CmarkParser(
          options: CmarkParserOptions(
            keepUndefinedFootnoteReferences: keepUndefined,
          ),
        )..feed('${entry.key}$_definitions');
        expect(_dump(parser.finishClone().firstChild!), entry.value);
        expect(_dump(parser.finish().firstChild!), entry.value);
      }
    });
  }

  test('undefined references stay in the text, in order', () {
    final doc = (CmarkParser()..feed('[^1][^2] b')).finish();
    expect(HtmlRenderer().render(doc), '<p>[^1][^2] b</p>\n');
  });

  test('a table cell that starts with a reference', () {
    final doc = (CmarkParser()
          ..feed('| a |\n|---|\n| [^1][^2] b |$_definitions'))
        .finish();
    expect(_dump(doc.firstChild!), 'a{1}{2} b');
  });
}
