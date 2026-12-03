import 'package:flutter/material.dart';

import '../lembretes.dart';
import '../logica.dart';
import '../main.dart';
import '../models.dart';
import 'comum.dart';

String _ddmm(DateTime d) => dataBr(d).substring(0, 5);

Future<void> pagarContas(BuildContext context, List<Conta> contas, VoidCallback recarregar) async {
  final novas = await db.pagar(contas, hoje());
  for (final c in contas) {
    await Lembretes.cancelar(c.id!);
  }
  for (final n in novas) {
    await Lembretes.agendar(n, diasAviso);
  }
  recarregar();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      // com ação, o Flutter deixa o aviso na tela até ser fechado; aqui ele some sozinho
      persist: false,
      duration: const Duration(seconds: 5),
      content: Text(contas.length == 1 ? '${contas.single.descricao} paga' : '${contas.length} contas pagas'),
      action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () async {
            await desfazerPagamentos(contas);
            if (context.mounted) recarregar();
          })));
}

Future<void> desfazerPagamentos(List<Conta> contas) async {
  for (final c in contas) {
    await db.desfazerPagamento(c);
  }
  await Lembretes.reagendarTodos(await db.contasEmAberto(), diasAviso);
}

Future<bool> editarConta(BuildContext context, [Conta? c]) async =>
    await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ContaForm(conta: c))) == true;

class ContaItem extends StatelessWidget {
  final Conta conta;
  final Widget leading;
  final Widget? trailing;
  final VoidCallback? onTap, onLongPress;
  const ContaItem(
      {super.key, required this.conta, required this.leading, this.trailing, this.onTap, this.onLongPress});

  /// Faixa colorida pela situação (atrasada / próxima / normal).
  static Widget faixa(BuildContext context, Conta c) => Container(
      width: 4, height: 36,
      decoration: BoxDecoration(
          color: _cor(context, situacao(c, hoje(), diasAviso)) ?? Colors.transparent,
          borderRadius: BorderRadius.circular(2)));

  /// Botão Pagar: cheio quando a conta está atrasada ou perto de vencer, discreto nas outras.
  static Widget botaoPagar(BuildContext context, Conta c, VoidCallback onPressed) {
    if (situacao(c, hoje(), diasAviso) != Situacao.normal) {
      return FilledButton(onPressed: onPressed, child: const Text('Pagar'));
    }
    final cs = Theme.of(context).colorScheme;
    return FilledButton(
        style: FilledButton.styleFrom(
            backgroundColor: cs.primaryContainer, foregroundColor: cs.onPrimaryContainer),
        onPressed: onPressed,
        child: const Text('Pagar'));
  }

  static Color? _cor(BuildContext context, Situacao s) => switch (s) {
        Situacao.atrasada => Theme.of(context).colorScheme.error,
        Situacao.proxima => Theme.of(context).colorScheme.tertiary,
        Situacao.normal => null,
      };

  String _quando(Situacao s, DateTime h) {
    final v = conta.vencimento;
    final txt = switch (s) {
      Situacao.atrasada => 'Atrasada · ${_ddmm(v)}',
      _ when v == h => 'Vence hoje',
      _ when v == DateTime(h.year, h.month, h.day + 1) => 'Vence amanhã · ${_ddmm(v)}',
      _ => 'Vence ${_ddmm(v)}',
    };
    final parcela = separarParcela(conta.descricao).$2;
    if (parcela != null) return '$txt · parcela $parcela';
    return conta.recorrente ? '$txt · mensal' : txt;
  }

  @override
  Widget build(BuildContext context) {
    final h = hoje();
    final s = situacao(conta, h, diasAviso);
    final t = Theme.of(context).textTheme;
    final cor = _cor(context, s);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(separarParcela(conta.descricao).$1,
                  style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(_quando(s, h),
                  style: t.bodySmall?.copyWith(
                      color: cor, fontWeight: cor == null ? null : FontWeight.w500)),
            ]),
          ),
          Text(reais(conta.valor), style: t.titleSmall?.copyWith(fontFeatures: tnum)),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ]),
      ),
    );
  }
}

class ContasTela extends StatefulWidget {
  const ContasTela({super.key});
  @override
  State<ContasTela> createState() => _ContasTelaState();
}

class _ContasTelaState extends State<ContasTela> {
  late Future<List<Conta>> _contas = db.contasEmAberto();
  final _sel = <int>{};
  final _fab = FabRolagem();

  // Sem escolha salva: mês atual e anteriores abertos, meses futuros recolhidos.
  final _meses = MesesAbertos('contas_meses', (mes) => !mes.isAfter(DateTime(hoje().year, hoje().month)));

  @override
  void dispose() {
    _fab.dispose();
    super.dispose();
  }

  void _recarregar() => setState(() {
        _sel.clear();
        _contas = db.contasEmAberto();
      });

  void _alternar(Conta c) => setState(() => _sel.contains(c.id) ? _sel.remove(c.id) : _sel.add(c.id!));

  Future<void> _pagar(List<Conta> contas) => pagarContas(context, contas, _recarregar);

  Widget _check(BuildContext context, bool on) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 22, height: 22,
      decoration: BoxDecoration(
        color: on ? cs.primary : null,
        border: on ? null : Border.all(color: cs.outline, width: 2),
        borderRadius: BorderRadius.circular(7),
      ),
      child: on ? Icon(Icons.check, size: 16, color: cs.onPrimary) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return carregando(_contas, (contas) {
      final selecionando = _sel.isNotEmpty;
      final escolhidas = contas.where((c) => _sel.contains(c.id)).toList();
      final h = hoje();
      final atrasadas = contas.where((c) => c.vencimento.isBefore(h)).toList();
      final emDia = porMes(contas.where((c) => !c.vencimento.isBefore(h)), (c) => c.vencimento);

      Widget item(Conta c) => ContaItem(
            conta: c,
            leading: selecionando ? _check(context, _sel.contains(c.id)) : ContaItem.faixa(context, c),
            trailing: selecionando ? null : ContaItem.botaoPagar(context, c, () => _pagar([c])),
            onTap: selecionando
                ? () => _alternar(c)
                : () async {
                    if (await editarConta(context, c)) _recarregar();
                  },
            onLongPress: () => _alternar(c),
          );

      return Scaffold(
        floatingActionButton: selecionando
            ? null
            : _fab.botao(FloatingActionButton(
                tooltip: 'Nova conta',
                onPressed: () async {
                  if (await editarConta(context)) _recarregar();
                },
                child: const Icon(Icons.add))),
        bottomNavigationBar: !selecionando
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: FilledButton(
                  style: botaoGrande,
                  onPressed: () => _pagar(escolhidas),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('Pagar ${escolhidas.length} conta${escolhidas.length == 1 ? '' : 's'}'),
                    Text(reais(soma(escolhidas.map((c) => c.valor))),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: tnum)),
                  ]),
                ),
              ),
        body: _fab.lista(ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 96), children: [
          SizedBox(
            height: 48,
            child: selecionando
                ? Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(plural(_sel.length, 'selecionada'), style: t.titleMedium),
                    TextButton(onPressed: () => setState(_sel.clear), child: const Text('Cancelar')),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(
                        contas.isEmpty
                            ? 'Nenhuma conta em aberto'
                            : '${contas.length} em aberto · ${reais(soma(contas.map((c) => c.valor)))}',
                        style: t.bodyMedium?.copyWith(color: cs.onSurface, fontWeight: FontWeight.w500)),
                    if (contas.length > 1)
                      Text('Segure uma conta para pagar várias de uma vez',
                          style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ]),
          ),
          if (atrasadas.isNotEmpty) ...[
            const SizedBox(height: 8),
            CabecalhoMes(
                titulo: 'Atrasadas', total: soma(atrasadas.map((c) => c.valor)),
                detalhe: plural(atrasadas.length, 'conta'), cor: cs.error),
            Grupo(children: [for (final c in atrasadas) item(c)]),
          ],
          for (final MapEntry(key: mes, value: doMes) in emDia.entries) ...[
            const SizedBox(height: 8),
            MesRecolhivel(
                titulo: nomeMes(mes), total: soma(doMes.map((c) => c.valor)),
                detalhe: plural(doMes.length, 'conta'),
                aberto: _meses.aberto(mes), onTap: () => setState(() => _meses.alternar(mes)),
                children: [for (final c in doMes) item(c)]),
          ],
        ])),
      );
    });
  }
}

class ContaForm extends StatefulWidget {
  final Conta? conta;
  const ContaForm({super.key, this.conta});
  @override
  State<ContaForm> createState() => _ContaFormState();
}

class _ContaFormState extends State<ContaForm> {
  final _form = GlobalKey<FormState>();
  late final _descricao = TextEditingController(text: widget.conta?.descricao);
  late final _valor = TextEditingController(
      text: widget.conta == null ? '' : centavosTexto(widget.conta!.valor));
  late DateTime _vencimento = widget.conta?.vencimento ?? hoje();
  late bool _recorrente = widget.conta?.recorrente ?? false;
  int _parcelas = 1;
  bool _parcelando = false;
  // parcelas alteradas à mão; as outras seguem valor e vencimento do topo
  final _valorParcela = <int, int>{};
  final _dataParcela = <int, DateTime>{};

  bool _salvando = false;

  // Conta nova: o valor digitado é o de cada parcela. Conta existente: é o total,
  // dividido entre as parcelas.
  int _valorDe(int i) {
    final alterado = _valorParcela[i];
    if (alterado != null) return alterado;
    final v = lerCentavos(_valor.text) ?? 0;
    return widget.conta == null ? v : dividir(v, _parcelas)[i];
  }
  DateTime _dataDe(int i) => _dataParcela[i] ?? somarMeses(_vencimento, i);

  Future<DateTime?> _escolherData(DateTime inicial) => showDatePicker(
      context: context, initialDate: inicial, firstDate: DateTime(2000), lastDate: DateTime(2100));

  Future<void> _salvar() async {
    if (_salvando || !_form.currentState!.validate()) return;
    _salvando = true;
    final descricao = _descricao.text.trim();
    final contas = _parcelas == 1
        ? [
            Conta(
                id: widget.conta?.id, descricao: descricao, valor: lerCentavos(_valor.text)!,
                vencimento: _vencimento, recorrente: _recorrente, origem: widget.conta?.origem)
          ]
        : [
            for (var i = 0; i < _parcelas; i++)
              Conta(
                  descricao: '$descricao (${i + 1}/$_parcelas)', valor: _valorDe(i),
                  vencimento: _dataDe(i), recorrente: false)
          ];
    final List<Conta> salvas;
    try {
      salvas = widget.conta != null && _parcelas > 1
          ? await db.parcelar(widget.conta!.id!, contas)
          : [for (final c in contas) c.comId(await db.salvarConta(c))];
    } on StateError catch (e) {
      _salvando = false;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    for (final c in salvas) {
      await Lembretes.cancelar(c.id!);
      await Lembretes.agendar(c, diasAviso);
    }
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _pagarParte() async {
    final c = widget.conta!;
    final v = await pedirValor(context, 'Pagar uma parte', menorQue: c.valor);
    if (v == null) return;
    await db.pagarParte(c, v, hoje());
    await Lembretes.cancelar(c.id!);
    await Lembretes.agendar(Conta(
        id: c.id, descricao: c.descricao, valor: c.valor - v, vencimento: c.vencimento,
        recorrente: c.recorrente), diasAviso);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${reais(v)} pagos · faltam ${reais(c.valor - v)}')));
    Navigator.pop(context, true);
  }

  Future<void> _excluir() async {
    if (!await confirmar(context, 'Excluir conta?', 'Excluir')) return;
    await db.excluirConta(widget.conta!.id!);
    await Lembretes.cancelar(widget.conta!.id!);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final nova = widget.conta == null;
    final varias = _parcelas > 1;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(nova ? 'Nova conta' : 'Editar conta'),
        actions: [
          if (!nova)
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Excluir', onPressed: _excluir),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          TextFormField(
            controller: _descricao,
            autofocus: nova,
            decoration: const InputDecoration(labelText: 'Descrição'),
            validator: (v) => v == null || v.trim().isEmpty ? 'Obrigatório' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _valor,
            decoration: InputDecoration(
                labelText: !varias ? 'Valor' : nova ? 'Valor da parcela' : 'Valor total',
                prefixText: 'R\$ '),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: varias ? (_) => setState(() {}) : null,
            validator: (v) => lerCentavos(v ?? '') == null ? 'Valor inválido' : null,
          ),
          // Ao editar, o campo de parcelas só aparece depois de tocar em "Parcelar".
          if (nova || _parcelando) ...[
          const SizedBox(height: 12),
          TextFormField(
            initialValue: '$_parcelas',
            autofocus: !nova,
            decoration: InputDecoration(
                labelText: 'Parcelas',
                suffixIcon: nova
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Não parcelar',
                        onPressed: () => setState(() {
                              _parcelando = false;
                              _parcelas = 1;
                            }))),
            keyboardType: TextInputType.number,
            onChanged: (v) {
              final n = int.tryParse(v.trim());
              if (n != null && n >= 1 && n <= 360) setState(() => _parcelas = n);
            },
            validator: (v) {
              final n = int.tryParse(v?.trim() ?? '');
              return n == null || n < 1 || n > 360 ? 'Entre 1 e 360' : null;
            },
          ),
          ],
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              ListTile(
                title: Text(varias ? '1º vencimento' : 'Vencimento'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(dataBr(_vencimento), style: t.titleSmall?.copyWith(fontFeatures: tnum)),
                  const SizedBox(width: 4),
                  const Icon(Icons.edit_calendar_outlined, size: 20),
                ]),
                onTap: () async {
                  final d = await _escolherData(_vencimento);
                  if (d != null) setState(() => _vencimento = d);
                },
              ),
              if (!varias) ...[
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Repete todo mês'),
                  value: _recorrente,
                  onChanged: (v) => setState(() => _recorrente = v),
                ),
              ],
            ]),
          ),
          if (varias) ...[
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Parcelas', style: t.titleMedium),
              Text('Total ${reais(soma([for (var i = 0; i < _parcelas; i++) _valorDe(i)]))}',
                  style: t.bodyMedium?.copyWith(fontFeatures: tnum)),
            ]),
            const SizedBox(height: 8),
            Grupo(children: [
              for (var i = 0; i < _parcelas; i++)
                ListTile(
                  title: Text('${i + 1}/$_parcelas'),
                  subtitle: Text('Vence ${dataBr(_dataDe(i))}'),
                  onTap: () async {
                    final d = await _escolherData(_dataDe(i));
                    if (d != null) setState(() => _dataParcela[i] = d);
                  },
                  trailing: TextButton(
                    onPressed: () async {
                      final v = await pedirValor(context, 'Parcela ${i + 1}', inicial: _valorDe(i));
                      if (v != null) setState(() => _valorParcela[i] = v);
                    },
                    child: Text(reais(_valorDe(i)), style: const TextStyle(fontFeatures: tnum)),
                  ),
                ),
            ]),
            const SizedBox(height: 4),
            Text('Toque na data ou no valor para mudar uma parcela.',
                style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 24),
          FilledButton(
              style: botaoGrande,
              onPressed: _salvar,
              child: Text(!varias
                  ? 'Salvar'
                  : nova
                      ? 'Criar $_parcelas parcelas'
                      : 'Dividir em $_parcelas parcelas')),
          if (!nova && !_parcelando) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _pagarParte,
                    icon: const Icon(Icons.payments_outlined, size: 20),
                    label: const Text('Pagar uma parte')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () => setState(() {
                      _parcelando = true;
                      _parcelas = 2;
                    }),
                    icon: const Icon(Icons.call_split, size: 20),
                    label: const Text('Parcelar')),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
