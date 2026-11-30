import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rumo_app/features/auth/widgets/simple_markdown.dart';

void main() {
  Future<String> render(WidgetTester tester, String data) async {
    await tester.pumpWidget(CupertinoApp(
      home: SingleChildScrollView(child: SimpleMarkdown(data)),
    ));
    return tester
        .widgetList<RichText>(find.byType(RichText))
        .map((t) => t.text.toPlainText())
        .join('\n');
  }

  testWidgets('não mostra a marcação do Markdown', (tester) async {
    final text = await render(tester, '''
# Título
## Seção
Texto com **negrito** no meio.

- item

> **Nota**: citação

---

| Terceiro | Dados |
|---|---|
| AWS | logs |
''');

    expect(text, contains('Título'));
    expect(text, contains('Texto com negrito no meio.'));
    expect(text, contains('item'));
    expect(text, contains('Nota: citação'));
    expect(text, contains('AWS\nDados: logs'));
    for (final mark in ['#', '**', '|', '---', '>']) {
      expect(text, isNot(contains(mark)));
    }
  });

  testWidgets('a Política de Privacidade inteira sai sem marcação',
      (tester) async {
    final text = await render(
        tester, File('POLITICA_DE_PRIVACIDADE.md').readAsStringSync());

    expect(text, contains('1.3 Rastreamento da equipe (opcional)'));
    expect(text, contains('Amazon Web Services (AWS)'));
    for (final mark in ['##', '**', '|']) {
      expect(text, isNot(contains(mark)));
    }
  });
}
