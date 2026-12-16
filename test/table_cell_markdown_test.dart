import 'package:cmark_gfm_dart/cmark_gfm_dart.dart';
import 'package:test/test.dart';

List<List<String>> _cellMarkdown(CmarkNode root) {
  final rows = <List<String>>[];
  void walk(CmarkNode node) {
    if (node.type == CmarkNodeType.tableRow) {
      rows.add([
        for (var c = node.firstChild; c != null; c = c.next)
          if (c.type == CmarkNodeType.tableCell) c.tableCellMarkdown,
      ]);
      return;
    }
    for (var c = node.firstChild; c != null; c = c.next) {
      walk(c);
    }
  }

  walk(root);
  return rows;
}

CmarkNode _parse(String markdown) => (CmarkParser()..feed(markdown)).finish();

/// Writes [rows] as a GFM table, the first row as the header.
String _table(List<List<String>> rows) {
  final buffer = StringBuffer();
  for (var i = 0; i < rows.length; i++) {
    buffer.writeln('| ${rows[i].join(' | ')} |');
    if (i == 0) {
      buffer.writeln('|${List.filled(rows[0].length, '---').join('|')}|');
    }
  }
  return buffer.toString();
}

void main() {
  group('tableCellMarkdown', () {
    test('keeps links, titles, emphasis and code as written', () {
      final doc = _parse(
        '| Item | Price |\n'
        '|---|---:|\n'
        '| [Card](https://example.com/a?b=1 "Title") | \$1,799.99 |\n'
        '| **Total** | _\$3,014.92_ `x` ~~y~~ |\n',
      );
      expect(_cellMarkdown(doc), [
        ['Item', 'Price'],
        ['[Card](https://example.com/a?b=1 "Title")', r'$1,799.99'],
        ['**Total**', r'_$3,014.92_ `x` ~~y~~'],
      ]);
    });

    test('puts back the backslash before each pipe', () {
      final doc = _parse(
        '| a | b |\n'
        '|---|---|\n'
        r'| `x \| y` and \*lit\* | a\\\|b |'
        '\n',
      );
      expect(_cellMarkdown(doc).last, [
        r'`x \| y` and \*lit\*',
        r'a\\\|b',
      ]);
    });

    test('a short row has empty cells', () {
      final doc = _parse('| a | b | c |\n|---|---|---|\n| [x](u) |\n');
      expect(_cellMarkdown(doc).last, ['[x](u)', '', '']);
    });

    test('a reference link keeps its label', () {
      final doc = _parse('| a |\n|---|\n| [x][r] |\n\n[r]: https://e.com\n');
      expect(_cellMarkdown(doc).last, ['[x][r]']);
    });

    test('a table of the cells parses to the same HTML', () {
      const markdown = '| Name | Link `a\\|b` |\n'
          '|---|---|\n'
          r'| \\\| *em* | [l\|m](https://e.com/p "t") |'
          '\n'
          r'| <b>hi</b> \_ | ![img](i.png) **s** a\|b |'
          '\n'
          '| https://auto.link | \$x\$ [^1] |\n';
      final doc = _parse(markdown);
      final again = _parse(_table(_cellMarkdown(doc)));
      expect(HtmlRenderer().render(again), HtmlRenderer().render(doc));
    });

    test('kept by finishClone while the table streams', () {
      const markdown = '| a | b |\n|---|---|\n| [x](https://e.com) | **y** |\n';
      const finalRows = [
        ['a', 'b'],
        ['[x](https://e.com)', '**y**'],
      ];
      final parser = CmarkParser();
      for (var i = 0; i < markdown.length; i++) {
        parser.feed(markdown[i]);
        // A partial cell holds the start of its final source.
        final rows = _cellMarkdown(parser.finishClone());
        for (var r = 0; r < rows.length; r++) {
          for (var c = 0; c < rows[r].length; c++) {
            expect(finalRows[r][c], startsWith(rows[r][c]),
                reason: 'after ${i + 1} characters, row $r, column $c');
          }
        }
      }
      expect(_cellMarkdown(parser.finishClone()).last,
          ['[x](https://e.com)', '**y**']);
      expect(
          _cellMarkdown(parser.finish()).last, ['[x](https://e.com)', '**y**']);
    });

    test('kept by deepCopy', () {
      final doc = _parse('| a |\n|---|\n| [x](u) |\n');
      expect(_cellMarkdown(doc.deepCopy()).last, ['[x](u)']);
    });

    test('throws for a node that is not a table cell', () {
      final doc = _parse('| a |\n|---|\n');
      expect(() => doc.tableCellMarkdown, throwsStateError);
      expect(() => doc.firstChild!.tableCellMarkdown, throwsStateError);
    });
  });
}
