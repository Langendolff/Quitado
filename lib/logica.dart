import 'models.dart';

const meses = ['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho',
  'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'];

/// Mesmo dia [n] meses depois; cai no último dia se o mês for mais curto.
DateTime somarMeses(DateTime v, int n) {
  final ultimoDia = DateTime(v.year, v.month + n + 1, 0).day; // dia 0 = último do mês anterior
  return DateTime(v.year, v.month + n, v.day > ultimoDia ? ultimoDia : v.day);
}

DateTime proximoVencimento(DateTime v) => somarMeses(v, 1);

enum Situacao { atrasada, proxima, normal }

Situacao situacao(Conta c, DateTime hoje, int dias) {
  if (c.vencimento.isBefore(hoje)) return Situacao.atrasada;
  if (!c.vencimento.isAfter(DateTime(hoje.year, hoje.month, hoje.day + dias))) {
    return Situacao.proxima;
  }
  return Situacao.normal;
}

class Resumo {
  final int recebido, pago, aPagar;
  const Resumo(this.recebido, this.pago, this.aPagar);
  int get sobrou => recebido - pago;
}

int soma(Iterable<int> v) => v.fold(0, (a, b) => a + b);

/// Divide [total] em [n] partes inteiras que somam [total]; os centavos que sobram
/// vão para as primeiras (1000 / 3 → 334, 333, 333).
List<int> dividir(int total, int n) =>
    [for (var i = 0; i < n; i++) total ~/ n + (i < total % n ? 1 : 0)];

/// Agrupa por mês (DateTime(ano, mes)), mantendo a ordem em que os meses aparecem.
Map<DateTime, List<T>> porMes<T>(Iterable<T> itens, DateTime Function(T) data) {
  final m = <DateTime, List<T>>{};
  for (final i in itens) {
    final d = data(i);
    (m[DateTime(d.year, d.month)] ??= []).add(i);
  }
  return m;
}

String nomeMes(DateTime d) => '${meses[d.month - 1]} ${d.year}';

/// "TV (2/10)" → ("TV", "2/10"); sem parcela no fim → (descricao, null).
(String, String?) separarParcela(String descricao) {
  final m = RegExp(r'^(.+) \((\d+/\d+)\)$').firstMatch(descricao);
  return m == null ? (descricao, null) : (m[1]!, m[2]);
}

/// Chave "2026-12" usada nos totais por mês do banco.
String chaveMes(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

Resumo resumoMes(int ano, int mes, List<Receita> receitas, List<Conta> pagas, List<Conta> abertas) {
  bool noMes(DateTime? d) => d != null && d.year == ano && d.month == mes;
  return Resumo(
    soma(receitas.where((r) => noMes(r.data)).map((r) => r.valor)),
    soma(pagas.where((c) => noMes(c.pagoEm)).map((c) => c.valor)),
    soma(abertas.where((c) => noMes(c.vencimento)).map((c) => c.valor)),
  );
}

String reais(int c) {
  final inteiro = (c.abs() ~/ 100)
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  final cent = (c.abs() % 100).toString().padLeft(2, '0');
  return '${c < 0 ? '-' : ''}R\$ $inteiro,$cent';
}

/// "1.234,56" → 123456. Sem vírgula, o ponto é decimal ("12.50" → 1250),
/// exceto milhar bem formado ("1.500" → 150000).
/// Retorna null se inválido, <= 0 ou absurdo (> 1e10).
int? lerCentavos(String t) {
  var s = t.trim();
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(s)) {
    s = s.replaceAll('.', '');
  }
  final v = double.tryParse(s);
  if (v == null || !v.isFinite || v <= 0 || v > 1e10) return null;
  return (v * 100).round();
}

String centavosTexto(int c) => (c / 100).toStringAsFixed(2).replaceAll('.', ',');

String dataBr(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
