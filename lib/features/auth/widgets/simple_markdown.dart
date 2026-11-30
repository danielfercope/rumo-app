import 'package:flutter/cupertino.dart';

/// Mostra o subconjunto de Markdown usado nos textos do app (a Política de
/// Privacidade): títulos, parágrafos, listas, citações, tabelas, separadores e
/// **negrito**. Cada linha do arquivo é um bloco.
class SimpleMarkdown extends StatelessWidget {
  const SimpleMarkdown(this.data, {super.key});

  final String data;

  static const _body = TextStyle(fontSize: 14, height: 1.45);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _blocks(context),
    );
  }

  List<Widget> _blocks(BuildContext context) {
    final blocks = <Widget>[];
    var header = <String>[];

    for (final raw in data.split('\n')) {
      final line = raw.trim();
      if (!line.startsWith('|')) header = [];
      if (line.isEmpty) continue;

      final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(line);
      if (heading != null) {
        final level = heading.group(1)!.length;
        blocks.add(_block(
          heading.group(2)!,
          style: TextStyle(
            fontSize: level == 1 ? 22 : (level == 2 ? 18 : 15),
            fontWeight: FontWeight.bold,
            height: 1.3,
          ),
          top: level == 1 ? 0 : 12,
        ));
      } else if (line == '---') {
        blocks.add(Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          height: 0.5,
          color: CupertinoColors.separator.resolveFrom(context),
        ));
      } else if (line.startsWith('|')) {
        final cells = line
            .substring(1, line.endsWith('|') ? line.length - 1 : line.length)
            .split('|')
            .map((c) => c.trim())
            .toList();
        if (cells.every((c) => RegExp(r'^:?-+:?$').hasMatch(c))) continue;
        // a 1ª linha dá nome às colunas; numa tela de celular cada linha
        // seguinte vira um item com "coluna: valor"
        if (header.isEmpty) {
          header = cells;
          continue;
        }
        blocks.add(_bullet([
          '**${cells.first}**',
          for (var i = 1; i < cells.length && i < header.length; i++)
            '${header[i]}: ${cells[i]}',
        ].join('\n')));
      } else if (line.startsWith('- ')) {
        blocks.add(_bullet(line.substring(2)));
      } else if (line.startsWith('>')) {
        blocks.add(Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          decoration: BoxDecoration(
            color:
                CupertinoColors.secondarySystemBackground.resolveFrom(context),
            borderRadius: BorderRadius.circular(8),
          ),
          child: _block(line.substring(1).trim()),
        ));
      } else {
        blocks.add(_block(line));
      }
    }
    return blocks;
  }

  Widget _block(String text, {TextStyle style = _body, double top = 0}) =>
      Padding(
        padding: EdgeInsets.only(top: top, bottom: 8),
        child: Text.rich(TextSpan(children: _spans(text)), style: style),
      );

  Widget _bullet(String text) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('•  ', style: _body),
            Expanded(child: _block(text)),
          ],
        ),
      );

  /// Trechos entre `**` saem em negrito.
  List<InlineSpan> _spans(String text) {
    final parts = text.split('**');
    return [
      for (var i = 0; i < parts.length; i++)
        if (parts[i].isNotEmpty)
          TextSpan(
            text: parts[i],
            style:
                i.isOdd ? const TextStyle(fontWeight: FontWeight.bold) : null,
          ),
    ];
  }
}
