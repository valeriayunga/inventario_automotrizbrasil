import 'package:material_ui/material_ui.dart';
import '../models/cuentas.dart';
import '../services/inventario_service.dart';

String dinero(num n) => '\$${n.toStringAsFixed(2)}';
String fechaCorta(DateTime f) => '${f.day}/${f.month}/${f.year}';

// Nombre del cliente con su apodo primero (igual que la web).
Widget nombreCliente(String nombre, String? apodo) => apodo == null
    ? Text(nombre, style: const TextStyle(fontWeight: FontWeight.w600))
    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(apodo,
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Colors.deepPurple)),
        Text(nombre,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      ]);

// Cuaderno de fiados: lo fiado se suma, los clientes abonan montos (supabase/abonos.sql).
// Para fiar repuestos: armar el carrito y tocar "Fiar".
class PorCobrarPage extends StatefulWidget {
  const PorCobrarPage({super.key});

  @override
  State<PorCobrarPage> createState() => _PorCobrarPageState();
}

class _Datos {
  final List<Map<String, dynamic>> deudas;
  final Map<String, List<Movimiento>> movimientos; // por cliente
  final Map<String, String> apodos;
  _Datos(this.deudas, this.movimientos, this.apodos);
}

class _PorCobrarPageState extends State<PorCobrarPage> {
  final _service = InventarioService();
  late Future<_Datos> _datos = _cargar();

  Future<_Datos> _cargar() async {
    final [d, f, a] = await Future.wait([
      _service.deudas(),
      _service.fiadosPendientes(),
      _service.abonos(),
    ]);
    final nombres = await _service.nombres([
      ...{for (final x in f) x['codigo'] as String}
    ]);
    final m = <String, List<Movimiento>>{};
    for (final x in f) {
      (m[x['cliente']] ??= []).add(Movimiento(
          DateTime.parse(x['fecha']).toLocal(),
          '${x['cantidad']} × ${nombres[x['codigo']] ?? x['codigo']}',
          cargo: x['cantidad'] * (x['precio'] as num).toDouble()));
    }
    for (final x in a) {
      (m[x['cliente']] ??= []).add(Movimiento(
          DateTime.parse(x['fecha']).toLocal(), '💵 Abono',
          abono: (x['monto'] as num).toDouble()));
    }
    final apodos =
        await _service.apodos([for (final x in d) x['cliente'] as String]);
    return _Datos(d, m, apodos);
  }

  Future<void> _actualizar() async {
    setState(() => _datos = _cargar());
    await _datos;
  }

  Future<void> _abonar(String cliente, double debe) async {
    final campo = TextEditingController();
    final monto = await showDialog<double>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Abono de $cliente'),
        content: TextField(
          controller: campo,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: 'Monto que pagó', helperText: 'Debe ${dinero(debe)}'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, debe),
              child: Text('Pagó todo · ${dinero(debe)}')),
          FilledButton(
              onPressed: () => Navigator.pop(
                  d, double.tryParse(campo.text.replaceAll(',', '.'))),
              child: const Text('Anotar')),
        ],
      ),
    );
    if (monto == null || !mounted) return;
    final aviso = ScaffoldMessenger.of(context);
    if (monto <= 0 || monto > debe + 0.001) {
      aviso.showSnackBar(SnackBar(
          content:
              Text('El monto debe ser mayor a 0 y hasta ${dinero(debe)}.')));
      return;
    }
    try {
      await _service.abonar(cliente, (monto * 100).round() / 100);
      aviso.showSnackBar(
          SnackBar(content: Text('Abono de ${dinero(monto)} anotado ✓')));
      _actualizar();
    } catch (e) {
      aviso.showSnackBar(SnackBar(content: Text('No se pudo anotar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Por cobrar')),
      body: RefreshIndicator(
        onRefresh: _actualizar,
        child: FutureBuilder(
          future: _datos,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(padding: const EdgeInsets.all(16), children: [
                Text('Error: ${snap.error}',
                    style: const TextStyle(color: Colors.red))
              ]);
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = snap.data!;
            final total =
                d.deudas.fold<double>(0, (s, x) => s + (x['debe'] as num));
            return ListView(padding: const EdgeInsets.all(12), children: [
              Card(
                color: Colors.amber.shade50,
                child: ListTile(
                  leading: Icon(Icons.account_balance_wallet_outlined,
                      color: Colors.amber.shade800, size: 32),
                  title: const Text('Total por cobrar'),
                  subtitle: Text('${d.deudas.length} clientes deben'),
                  trailing: Text(dinero(total),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                    'Para fiar repuestos: agrégalos al carrito y toca "Fiar".',
                    style: TextStyle(color: Colors.grey)),
              ),
              if (d.deudas.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(24),
                    child:
                        Text('Nadie debe nada.', textAlign: TextAlign.center)),
              for (final x in d.deudas)
                _deudor(x, d.movimientos[x['cliente']] ?? [],
                    d.apodos[x['cliente']]),
            ]);
          },
        ),
      ),
    );
  }

  Widget _deudor(Map<String, dynamic> x, List<Movimiento> m, String? apodo) {
    final cliente = x['cliente'] as String;
    final debe = (x['debe'] as num).toDouble();
    var saldo = 0.0;
    return Card(
      child: ExpansionTile(
        title: nombreCliente(cliente, apodo),
        subtitle:
            Text('Fiado ${dinero(x['fiado'])} · abonó ${dinero(x['abonado'])}'),
        trailing: Text(dinero(debe),
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.red.shade700)),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: () => _abonar(cliente, debe),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Anotar abono'),
            ),
          ),
          for (final MapEntry(key: mes, value: lista) in porMes(m).entries) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(6),
              color: Colors.grey.shade200,
              child: Text('📅 $mes',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            for (final mv in lista)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  SizedBox(
                      width: 44,
                      child: Text('${mv.fecha.day}/${mv.fecha.month}',
                          style: const TextStyle(color: Colors.grey))),
                  Expanded(child: Text(mv.detalle)),
                  Text(
                      mv.abono > 0
                          ? '−${dinero(mv.abono)}'
                          : '+${dinero(mv.cargo)}',
                      style: TextStyle(
                          color: mv.abono > 0
                              ? Colors.green.shade700
                              : Colors.black87)),
                  SizedBox(
                      width: 70,
                      child: Text(dinero(saldo += mv.cargo - mv.abono),
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontWeight: FontWeight.bold))),
                ]),
              ),
          ],
        ],
      ),
    );
  }
}
