import 'package:flutter/material.dart';

import '../logica.dart';
import '../main.dart';
import '../models.dart';
import 'comum.dart';

/// Números do mês escolhido e a comparação dos últimos 6 meses. A lista das contas
/// pagas fica na aba Histórico.
class ResumoTela extends StatefulWidget {
  final VoidCallback verHistorico;
  const ResumoTela({super.key, required this.verHistorico});
  @override
  State<ResumoTela> createState() => _ResumoTelaState();
}

class _ResumoTelaState extends State<ResumoTela> {
  DateTime _mes = DateTime(hoje().year, hoje().month);
  late Future<(Resumo, Map<String, int>, Map<String, int>)> _dados = _carregar();

  Future<(Resumo, Map<String, int>, Map<String, int>)> _carregar() async {
    final (recebido, pago) = await db.totaisPorMes();
    final r = resumoMes(_mes.year, _mes.month, const [], const [], await db.contasEmAberto());
    final k = chaveMes(_mes);
    return (Resumo(recebido[k] ?? 0, pago[k] ?? 0, r.aPagar), recebido, pago);
  }

  void _irPara(DateTime m) => setState(() {
        _mes = m;
        _dados = _carregar();
      });

  Widget _numero(BuildContext context, String rotulo, int valor, {Color? cor, bool destaque = false}) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Card(
        color: destaque ? cs.primary : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rotulo,
                style: t.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: destaque ? cs.onPrimary.withValues(alpha: .7) : cs.onSurfaceVariant)),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(reais(valor),
                  style: t.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700, fontFeatures: tnum,
                      color: destaque ? cs.onPrimary : cor)),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return carregando(_dados, (d) {
      final (r, recebidos, pagos) = d;
      bool temDados(DateTime m) => recebidos.containsKey(chaveMes(m)) || pagos.containsKey(chaveMes(m));
      // pula os meses vazios do começo (antes de o app ter dados), mas mantém o escolhido
      final ultimos = [for (var i = 5; i >= 0; i--) DateTime(_mes.year, _mes.month - i)]
          .skipWhile((m) => !temDados(m) && m != _mes)
          .toList();
      final maior = [
        for (final m in ultimos) ...[recebidos[chaveMes(m)] ?? 0, pagos[chaveMes(m)] ?? 0]
      ].fold(1, (a, b) => b > a ? b : a);
      return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        SeletorMes(mes: _mes, onChanged: _irPara),
        const SizedBox(height: 8),
        Row(children: [
          _numero(context, 'Recebido', r.recebido, cor: cs.primary),
          const SizedBox(width: 12),
          _numero(context, 'Pago', r.pago),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _numero(context, 'Sobrou no mês', r.sobrou, destaque: true),
          const SizedBox(width: 12),
          _numero(context, 'Ainda a pagar', r.aPagar, cor: r.aPagar > 0 ? cs.error : null),
        ]),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: Text('Últimos 6 meses', style: t.titleMedium)),
          _Legenda(cor: cs.primary, texto: 'Recebido'),
          const SizedBox(width: 12),
          _Legenda(cor: cs.tertiary, texto: 'Pago'),
        ]),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(children: [
              for (final m in ultimos)
                _LinhaMes(
                  mes: m,
                  recebido: recebidos[chaveMes(m)] ?? 0,
                  pago: pagos[chaveMes(m)] ?? 0,
                  maior: maior,
                  selecionado: m == _mes,
                  onTap: () => _irPara(m),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: widget.verHistorico,
          icon: const Icon(Icons.history, size: 20),
          label: const Text('Ver contas pagas no Histórico'),
        ),
      ]);
    });
  }
}

class _Legenda extends StatelessWidget {
  final Color cor;
  final String texto;
  const _Legenda({required this.cor, required this.texto});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(texto, style: Theme.of(context).textTheme.bodySmall),
      ]);
}

/// Uma linha do comparativo: mês, barra do recebido e barra do pago, na mesma escala.
class _LinhaMes extends StatelessWidget {
  final DateTime mes;
  final int recebido, pago, maior;
  final bool selecionado;
  final VoidCallback onTap;
  const _LinhaMes(
      {required this.mes, required this.recebido, required this.pago, required this.maior,
      required this.selecionado, required this.onTap});

  Widget _barra(BuildContext context, int valor, Color cor) {
    final t = Theme.of(context).textTheme;
    return Row(children: [
      Expanded(
        child: LayoutBuilder(
          builder: (_, c) => Align(
            alignment: Alignment.centerLeft,
            child: Container(
              height: 8,
              width: valor == 0 ? 2 : c.maxWidth * valor / maior,
              decoration: BoxDecoration(
                  color: valor == 0 ? cor.withValues(alpha: .3) : cor, borderRadius: BorderRadius.circular(4)),
            ),
          ),
        ),
      ),
      SizedBox(
        width: 96,
        child: Text(reais(valor),
            textAlign: TextAlign.right, style: t.bodySmall?.copyWith(fontFeatures: tnum)),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: selecionado ? cs.primaryContainer.withValues(alpha: .5) : null,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(children: [
          SizedBox(
            width: 44,
            child: Text(meses[mes.month - 1].substring(0, 3),
                style: t.bodyMedium?.copyWith(fontWeight: selecionado ? FontWeight.w700 : FontWeight.w500)),
          ),
          Expanded(
            child: Column(children: [
              _barra(context, recebido, cs.primary),
              const SizedBox(height: 4),
              _barra(context, pago, cs.tertiary),
            ]),
          ),
        ]),
      ),
    );
  }
}
