import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../logica.dart';
import '../main.dart' show prefs;

const tnum = [FontFeature.tabularFigures()];

class SeletorMes extends StatelessWidget {
  final DateTime mes;
  final ValueChanged<DateTime> onChanged;
  const SeletorMes({super.key, required this.mes, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: 'Mês anterior',
          onPressed: () => onChanged(DateTime(mes.year, mes.month - 1))),
      Text('${meses[mes.month - 1]} ${mes.year}', style: Theme.of(context).textTheme.titleLarge),
      IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: 'Próximo mês',
          onPressed: () => onChanged(DateTime(mes.year, mes.month + 1))),
    ]);
  }
}

/// Card branco arredondado com itens separados por divisores.
class Grupo extends StatelessWidget {
  final List<Widget> children;
  const Grupo({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            children[i],
          ],
        ]),
      ),
    );
  }
}

/// "Dezembro 2026 ............ R$ 1.234,56" acima de um grupo de contas.
/// Com [onTap], vira um botão de recolher/expandir e mostra a seta.
class CabecalhoMes extends StatelessWidget {
  final String titulo;
  final int total;
  final String? detalhe;
  final Color? cor;
  final bool? aberto;
  final VoidCallback? onTap;
  const CabecalhoMes(
      {super.key, required this.titulo, required this.total, this.detalhe, this.cor, this.aberto, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final c = cor ?? cs.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
        child: Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: titulo, style: t.titleSmall?.copyWith(color: c)),
              if (detalhe != null) TextSpan(text: '  ·  $detalhe', style: t.bodySmall?.copyWith(color: c)),
            ])),
          ),
          Text(reais(total), style: t.titleSmall?.copyWith(color: c, fontFeatures: tnum)),
          if (aberto != null) ...[
            const SizedBox(width: 4),
            AnimatedRotation(
              turns: aberto! ? 0.5 : 0,
              duration: const Duration(milliseconds: 200),
              child: Icon(Icons.expand_more, size: 22, color: c),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Esconde o botão + enquanto a lista rola para baixo e o traz de volta ao subir,
/// para ele não ficar por cima dos botões das linhas.
class FabRolagem {
  final _visivel = ValueNotifier(true);

  Widget lista(Widget child) => NotificationListener<UserScrollNotification>(
        onNotification: (n) {
          final m = n.metrics;
          // lista que não rola, ou parada no topo: o botão sempre aparece
          _visivel.value = switch (n.direction) {
            _ when m.maxScrollExtent <= 0 => true,
            ScrollDirection.reverse => false,
            ScrollDirection.forward => true,
            ScrollDirection.idle => _visivel.value || m.pixels <= m.minScrollExtent,
          };
          return false;
        },
        child: child,
      );

  Widget botao(Widget fab) => ValueListenableBuilder<bool>(
        valueListenable: _visivel,
        builder: (_, v, child) => AnimatedScale(
            scale: v ? 1 : 0, duration: const Duration(milliseconds: 180), child: child),
        child: fab,
      );

  void dispose() => _visivel.dispose();
}

/// Quais meses de uma lista estão abertos ("2026-12" → aberto), guardado entre sessões
/// em [chavePrefs]. Mês sem escolha salva segue [padrao].
class MesesAbertos {
  final String chavePrefs;
  final bool Function(DateTime mes) padrao;
  MesesAbertos(this.chavePrefs, this.padrao);

  late final Map<String, bool> _meses = {
    for (final s in prefs.getStringList(chavePrefs) ?? const <String>[])
      s.split('=').first: s.endsWith('=1'),
  };

  bool aberto(DateTime mes) => _meses[chaveMes(mes)] ?? padrao(mes);

  void alternar(DateTime mes) {
    _meses[chaveMes(mes)] = !aberto(mes);
    prefs.setStringList(chavePrefs, [for (final e in _meses.entries) '${e.key}=${e.value ? 1 : 0}']);
  }
}

/// Grupo de um mês com cabeçalho que recolhe e expande.
class MesRecolhivel extends StatelessWidget {
  final String titulo;
  final int total;
  final String detalhe;
  final bool aberto;
  final VoidCallback onTap;
  final List<Widget> children;
  const MesRecolhivel(
      {super.key, required this.titulo, required this.total, required this.detalhe,
      required this.aberto, required this.onTap, required this.children});

  @override
  Widget build(BuildContext context) => Column(children: [
        CabecalhoMes(titulo: titulo, total: total, detalhe: detalhe, aberto: aberto, onTap: onTap),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: aberto ? Grupo(children: children) : const SizedBox(width: double.infinity),
        ),
      ]);
}

String plural(int n, String palavra) => '$n $palavra${n == 1 ? '' : 's'}';

class Vazio extends StatelessWidget {
  final String texto;
  const Vazio(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
            child: Text(texto,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
      );
}

Future<bool> confirmar(BuildContext context, String titulo, String acao) async =>
    await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(titulo),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(acao)),
              ],
            )) ==
    true;

/// FutureBuilder com carregando/erro padrão.
Widget carregando<T>(Future<T> f, Widget Function(T) pronto) => FutureBuilder<T>(
      future: f,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Erro: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return pronto(snap.data as T);
      },
    );

/// Botão de ação principal no rodapé e nos formulários.
final botaoGrande = FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(52),
    padding: const EdgeInsets.symmetric(horizontal: 20),
    textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)));

/// Diálogo com um campo de valor. Retorna centavos ou null se cancelado.
Future<int?> pedirValor(BuildContext context, String titulo, {int? inicial, int? menorQue}) {
  final form = GlobalKey<FormState>();
  final ctrl = TextEditingController(text: inicial == null ? '' : centavosTexto(inicial));
  void ok(BuildContext ctx) {
    if (form.currentState!.validate()) Navigator.pop(ctx, lerCentavos(ctrl.text));
  }

  return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
            title: Text(titulo),
            content: Form(
              key: form,
              child: TextFormField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Valor', prefixText: 'R\$ '),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onFieldSubmitted: (_) => ok(ctx),
                validator: (v) {
                  final c = lerCentavos(v ?? '');
                  if (c == null) return 'Valor inválido';
                  if (menorQue != null && c >= menorQue) return 'Precisa ser menor que ${reais(menorQue)}';
                  return null;
                },
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              TextButton(onPressed: () => ok(ctx), child: const Text('OK')),
            ],
          ));
}
