import 'package:flutter/material.dart';

import '../logica.dart';
import '../main.dart';
import '../models.dart';
import 'comum.dart';
import 'contas.dart';

/// Todas as contas pagas, por ano (recolhível) e, dentro dele, por mês do pagamento.
class HistoricoTela extends StatefulWidget {
  const HistoricoTela({super.key});
  @override
  State<HistoricoTela> createState() => _HistoricoTelaState();
}

class _HistoricoTelaState extends State<HistoricoTela> {
  late Future<List<Conta>> _pagas = db.contasPagas();
  // Sem escolha salva: só o mês atual aberto; os anteriores começam recolhidos.
  final _meses = MesesAbertos('historico_meses', (mes) => mes == DateTime(hoje().year, hoje().month));

  Future<void> _desfazer(Conta c) async {
    if (!await confirmar(context, 'Desfazer pagamento de ${c.descricao}?', 'Desfazer')) return;
    await desfazerPagamentos([c]);
    if (mounted) setState(() => _pagas = db.contasPagas());
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return carregando(_pagas, (pagas) {
      if (pagas.isEmpty) return const Vazio('Nenhuma conta paga ainda');
      final anos = <int, List<Conta>>{};
      for (final c in pagas) {
        (anos[c.pagoEm!.year] ??= []).add(c);
      }
      return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Text('${plural(pagas.length, 'conta')} paga${pagas.length == 1 ? '' : 's'}'
            ' · ${reais(soma(pagas.map((c) => c.valor)))}',
            style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 8),
        for (final (i, MapEntry(key: ano, value: doAno)) in anos.entries.indexed)
          ExpansionTile(
            initiallyExpanded: i == 0,
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text('$ano', style: t.titleLarge),
            subtitle: Text(
                '${plural(doAno.length, 'paga')} · ${reais(soma(doAno.map((c) => c.valor)))}',
                style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant, fontFeatures: tnum)),
            children: [
              for (final MapEntry(key: mes, value: doMes) in porMes(doAno, (c) => c.pagoEm!).entries) ...[
                MesRecolhivel(
                    titulo: meses[mes.month - 1],
                    total: soma(doMes.map((c) => c.valor)),
                    detalhe: plural(doMes.length, 'conta'),
                    aberto: _meses.aberto(mes),
                    onTap: () => setState(() => _meses.alternar(mes)),
                    children: [
                  for (final c in doMes)
                    ListTile(
                      title: Text(separarParcela(c.descricao).$1, style: t.titleSmall),
                      subtitle: Text([
                        'Pago em ${dataBr(c.pagoEm!).substring(0, 5)}',
                        'venc. ${dataBr(c.vencimento).substring(0, 5)}',
                        if (separarParcela(c.descricao).$2 case final p?) 'parcela $p',
                      ].join(' · ')),
                      trailing: Text('− ${reais(c.valor)}', style: t.titleSmall?.copyWith(fontFeatures: tnum)),
                      onTap: () => _desfazer(c),
                    ),
                ]),
                const SizedBox(height: 4),
              ],
            ],
          ),
        const SizedBox(height: 4),
        Text('Toque numa conta para desfazer o pagamento.',
            style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ]);
    });
  }
}
