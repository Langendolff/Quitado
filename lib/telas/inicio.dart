import 'package:flutter/material.dart';

import '../logica.dart';
import '../main.dart';
import '../models.dart';
import 'comum.dart';
import 'contas.dart';
import 'receitas.dart';

class InicioTela extends StatefulWidget {
  final VoidCallback verContas;
  const InicioTela({super.key, required this.verContas});
  @override
  State<InicioTela> createState() => _InicioTelaState();
}

class _InicioTelaState extends State<InicioTela> {
  late Future<(int, List<Conta>, Resumo)> _dados = _carregar();

  Future<(int, List<Conta>, Resumo)> _carregar() async {
    final h = hoje();
    final abertas = await db.contasEmAberto();
    final fimDoMes = DateTime(h.year, h.month + 1, 0);
    final mes = resumoMes(h.year, h.month, await db.receitasDoMes(h.year, h.month),
        await db.pagasDoMes(h.year, h.month), const []);
    // falta pagar no mês inclui as atrasadas de meses anteriores
    final falta = soma(abertas.where((c) => !c.vencimento.isAfter(fimDoMes)).map((c) => c.valor));
    return (await db.saldo(), abertas, Resumo(mes.recebido, mes.pago, falta));
  }

  void _recarregar() => setState(() => _dados = _carregar());

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return carregando(_dados, (d) {
      final (saldo, abertas, mes) = d;
      final h = hoje();
      final proximas = abertas.where((c) => situacao(c, h, diasAviso) != Situacao.normal).toList();
      return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        _CartaoSaldo(
          saldo: saldo,
          novaReceita: () async {
            if (await editarReceita(context)) _recarregar();
          },
        ),
        const SizedBox(height: 12),
        _CartaoMes(mes: mes),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Para pagar em breve', style: t.titleMedium),
          TextButton(onPressed: widget.verContas, child: const Text('Ver todas')),
        ]),
        const SizedBox(height: 4),
        if (proximas.isEmpty) const Vazio('Nenhuma conta próxima'),
        if (proximas.isNotEmpty)
          Grupo(children: [
            for (final c in proximas)
              ContaItem(
                conta: c,
                leading: ContaItem.faixa(context, c),
                trailing: ContaItem.botaoPagar(context, c, () => pagarContas(context, [c], _recarregar)),
                onTap: () async {
                  if (await editarConta(context, c)) _recarregar();
                },
              ),
          ]),
      ]);
    });
  }
}

/// Mês atual: quanto já foi pago do que vence até o fim do mês.
class _CartaoMes extends StatelessWidget {
  final Resumo mes;
  const _CartaoMes({required this.mes});

  Widget _numero(TextTheme t, Color rotuloCor, String rotulo, int valor, Color? cor) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(rotulo, style: t.bodySmall?.copyWith(color: rotuloCor, fontWeight: FontWeight.w500)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(reais(valor),
                style: t.titleSmall?.copyWith(color: cor, fontWeight: FontWeight.w700, fontFeatures: tnum)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final total = mes.pago + mes.aPagar;
    final feito = total == 0 ? 1.0 : mes.pago / total;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(meses[hoje().month - 1], style: t.titleMedium)),
            Text(mes.aPagar == 0 ? 'Tudo pago' : '${(feito * 100).floor()}% pago',
                style: t.bodyMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
                value: feito, minHeight: 8, color: cs.primary, backgroundColor: cs.outlineVariant),
          ),
          const SizedBox(height: 16),
          Row(children: [
            _numero(t, cs.onSurfaceVariant, 'Recebido', mes.recebido, cs.primary),
            _numero(t, cs.onSurfaceVariant, 'Pago', mes.pago, null),
            _numero(t, cs.onSurfaceVariant, 'Falta pagar', mes.aPagar, mes.aPagar > 0 ? cs.error : null),
          ]),
        ]),
      ),
    );
  }
}

class _CartaoSaldo extends StatelessWidget {
  final int saldo;
  final VoidCallback novaReceita;
  const _CartaoSaldo({required this.saldo, required this.novaReceita});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const claro = Color(0xFFA8CDBD);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: saldo < 0
              ? const [Color(0xFF9A3412), Color(0xFF6B2309)]
              : const [Color(0xFF1E5B45), Color(0xFF143A2D)],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Saldo acumulado', style: t.bodyMedium?.copyWith(color: claro, fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(reais(saldo),
              style: const TextStyle(
                  fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: -1,
                  color: Colors.white, fontFeatures: tnum)),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: Text('Receitas menos contas pagas,\ndesde o início',
                style: t.bodySmall?.copyWith(color: claro)),
          ),
          FilledButton.icon(
            onPressed: novaReceita,
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE2F2EA), foregroundColor: const Color(0xFF143A2D)),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Receita'),
          ),
        ]),
      ]),
    );
  }
}
