import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/calculators.dart';
import '../../core/format.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

/// Tab pengganti Pengaturan: kumpulan kalkulator keuangan sederhana.
class CalculatorsScreen extends StatelessWidget {
  const CalculatorsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Kalkulator'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.sm,
          AppSpacing.page,
          AppSpacing.xxxl,
        ),
        children: const [
          _IntroCard(),
          SizedBox(height: AppSpacing.xl),
          _CalculatorGrid(),
        ],
      ),
    );
  }
}

/// Calculator cards arranged two per row.
class _CalculatorGrid extends StatelessWidget {
  const _CalculatorGrid();

  static const _cards = <Widget>[
    _CompoundCard(),
    _WasteCard(),
    _SubscriptionCard(),
    _SalaryCard(),
    _SmokingCard(),
    _SnackCard(),
    _SplitBillCard(),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.md;
        final width = ((constraints.maxWidth - gap) / 2).floorToDouble();
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final card in _cards)
              SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      border: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IdentityAvatar(icon: Icons.calculate_outlined, size: 40),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Hitung cepat'), style: text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Isi kolomnya, hasil langsung muncul. Angka hanya perkiraan, '
                  'bukan janji hasil.',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompoundCard extends StatefulWidget {
  const _CompoundCard();

  @override
  State<_CompoundCard> createState() => _CompoundCardState();
}

class _CompoundCardState extends State<_CompoundCard> {
  final _principal = TextEditingController();
  final _monthly = TextEditingController();
  final _rate = TextEditingController(text: '6');
  final _years = TextEditingController(text: '5');

  @override
  void dispose() {
    _principal.dispose();
    _monthly.dispose();
    _rate.dispose();
    _years.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final principal = parseAmount(_principal.text);
    final monthly = parseAmount(_monthly.text);
    final rate = parseDecimal(_rate.text);
    final years = parseAmount(_years.text);
    final total = compoundFinalValue(
      principal: principal,
      monthlyDeposit: monthly,
      annualRatePercent: rate,
      years: years,
    );
    final paid = principal + monthly * (years < 1 ? 12 : years * 12);

    return _CalcCard(
      title: tr('Bunga Majemuk'),
      subtitle: tr('Lihat hasil tabungan yang berbunga tiap bulan.'),
      icon: Icons.trending_up,
      color: context.palette.income,
      children: [
        _MoneyField(
          controller: _principal,
          label: tr('Modal awal'),
          onChanged: _refresh,
        ),
        _MoneyField(
          controller: _monthly,
          label: tr('Setoran per bulan'),
          onChanged: _refresh,
        ),
        _PercentField(
          controller: _rate,
          label: tr('Bunga per tahun (%)'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _years,
          label: tr('Lama (tahun)'),
          onChanged: _refresh,
        ),
        _ResultBox(
          rows: [
            _ResultRow('Nilai akhir', formatRupiah(total), strong: true),
            _ResultRow('Total setoran', formatRupiah(paid)),
            _ResultRow(
              'Bunga didapat',
              formatRupiah(total - paid),
              color: context.palette.income,
            ),
          ],
        ),
      ],
    );
  }

  void _refresh(String _) => setState(() {});
}

class _WasteCard extends StatefulWidget {
  const _WasteCard();

  @override
  State<_WasteCard> createState() => _WasteCardState();
}

class _WasteCardState extends State<_WasteCard> {
  final _daily = TextEditingController();
  final _years = TextEditingController(text: '1');
  final _rate = TextEditingController(text: '6');

  @override
  void dispose() {
    _daily.dispose();
    _years.dispose();
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final daily = parseAmount(_daily.text);
    final years = parseAmount(_years.text);
    final rate = parseDecimal(_rate.text);
    final months = years < 1 ? 12 : years * 12;
    final monthly = daily * 30;
    final total = monthly * months;
    final invested = futureValueOfMonthly(
      monthly: monthly,
      annualRatePercent: rate,
      years: years,
    );

    return _CalcCard(
      title: tr('Pemborosan Uang'),
      subtitle: tr('Uang kecil tiap hari kalau dikumpulkan jadi berapa.'),
      icon: Icons.local_fire_department_outlined,
      color: context.palette.expense,
      children: [
        _MoneyField(
          controller: _daily,
          label: tr('Boros per hari'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _years,
          label: tr('Lama (tahun)'),
          onChanged: _refresh,
        ),
        _PercentField(
          controller: _rate,
          label: tr('Bunga investasi per tahun (%)'),
          onChanged: _refresh,
        ),
        _ResultBox(
          rows: [
            _ResultRow('Per bulan', formatRupiah(monthly)),
            _ResultRow('Total terbuang', formatRupiah(total), strong: true),
            _ResultRow(
              'Kalau diinvestasikan',
              formatRupiah(invested),
              color: context.palette.income,
            ),
          ],
        ),
      ],
    );
  }

  void _refresh(String _) => setState(() {});
}

class _SubscriptionCard extends StatefulWidget {
  const _SubscriptionCard();

  @override
  State<_SubscriptionCard> createState() => _SubscriptionCardState();
}

class _SubscriptionCardState extends State<_SubscriptionCard> {
  final _price = TextEditingController();
  final _count = TextEditingController(text: '1');
  final _years = TextEditingController(text: '1');

  @override
  void dispose() {
    _price.dispose();
    _count.dispose();
    _years.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final price = parseAmount(_price.text);
    final count = parseAmount(_count.text);
    final years = parseAmount(_years.text);
    final monthly = price * count;
    final yearly = monthly * 12;
    final total = yearly * (years < 1 ? 1 : years);

    return _CalcCard(
      title: tr('Langganan'),
      subtitle: tr('Total biaya langganan aplikasi atau layanan.'),
      icon: Icons.subscriptions_outlined,
      color: context.palette.warning,
      children: [
        _MoneyField(
          controller: _price,
          label: tr('Harga per langganan (per bulan)'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _count,
          label: tr('Jumlah langganan'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _years,
          label: tr('Lama (tahun)'),
          onChanged: _refresh,
        ),
        _ResultBox(
          rows: [
            _ResultRow('Per bulan', formatRupiah(monthly)),
            _ResultRow('Per tahun', formatRupiah(yearly), strong: true),
            _ResultRow('Total selama $years tahun', formatRupiah(total)),
          ],
        ),
      ],
    );
  }

  void _refresh(String _) => setState(() {});
}

class _SalaryCard extends StatefulWidget {
  const _SalaryCard();

  @override
  State<_SalaryCard> createState() => _SalaryCardState();
}

class _SalaryCardState extends State<_SalaryCard> {
  final _gross = TextEditingController();
  final _deduction = TextEditingController();
  final _living = TextEditingController();

  @override
  void dispose() {
    _gross.dispose();
    _deduction.dispose();
    _living.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gross = parseAmount(_gross.text);
    final deduction = parseAmount(_deduction.text);
    final living = parseAmount(_living.text);
    final net = gross - deduction < 0 ? 0 : gross - deduction;
    final left = net - living;
    final ratio = net == 0 ? 0 : (left / net * 100).round();

    return _CalcCard(
      title: tr('Gaji'),
      subtitle: tr('Gaji bersih dan sisa setelah biaya hidup.'),
      icon: Icons.payments_outlined,
      color: context.palette.primary,
      children: [
        _MoneyField(
          controller: _gross,
          label: tr('Gaji kotor per bulan'),
          onChanged: _refresh,
        ),
        _MoneyField(
          controller: _deduction,
          label: tr('Potongan (pajak, BPJS, dll)'),
          onChanged: _refresh,
        ),
        _MoneyField(
          controller: _living,
          label: tr('Biaya hidup per bulan'),
          onChanged: _refresh,
        ),
        _ResultBox(
          rows: [
            _ResultRow('Gaji bersih', formatRupiah(net), strong: true),
            _ResultRow(
              'Sisa per bulan',
              formatRupiah(left),
              color: left < 0 ? context.palette.error : context.palette.income,
            ),
            _ResultRow('Sisa per tahun', formatRupiah(left * 12)),
            _ResultRow('Rasio sisa', '$ratio%'),
          ],
        ),
      ],
    );
  }

  void _refresh(String _) => setState(() {});
}

class _SmokingCard extends StatefulWidget {
  const _SmokingCard();

  @override
  State<_SmokingCard> createState() => _SmokingCardState();
}

class _SmokingCardState extends State<_SmokingCard> {
  final _price = TextEditingController();
  final _packs = TextEditingController(text: '1');
  final _years = TextEditingController(text: '1');

  @override
  void dispose() {
    _price.dispose();
    _packs.dispose();
    _years.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final price = parseAmount(_price.text);
    final packs = parseAmount(_packs.text);
    final years = parseAmount(_years.text);
    final daily = price * packs;
    final monthly = daily * 30;
    final yearly = monthly * 12;
    final total = yearly * (years < 1 ? 1 : years);

    return _CalcCard(
      title: tr('Rokok'),
      subtitle: tr('Uang rokok kalau dihitung setahun.'),
      icon: Icons.smoking_rooms_outlined,
      color: context.palette.error,
      children: [
        _MoneyField(
          controller: _price,
          label: tr('Harga per bungkus'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _packs,
          label: tr('Bungkus per hari'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _years,
          label: tr('Lama (tahun)'),
          onChanged: _refresh,
        ),
        _ResultBox(
          rows: [
            _ResultRow('Per hari', formatRupiah(daily)),
            _ResultRow('Per bulan', formatRupiah(monthly)),
            _ResultRow('Per tahun', formatRupiah(yearly), strong: true),
            _ResultRow('Total selama $years tahun', formatRupiah(total)),
          ],
        ),
      ],
    );
  }

  void _refresh(String _) => setState(() {});
}

class _SnackCard extends StatefulWidget {
  const _SnackCard();

  @override
  State<_SnackCard> createState() => _SnackCardState();
}

class _SnackCardState extends State<_SnackCard> {
  final _daily = TextEditingController();
  final _days = TextEditingController(text: '20');
  final _years = TextEditingController(text: '1');

  @override
  void dispose() {
    _daily.dispose();
    _days.dispose();
    _years.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final daily = parseAmount(_daily.text);
    final days = parseAmount(_days.text);
    final years = parseAmount(_years.text);
    final monthly = daily * days;
    final yearly = monthly * 12;
    final total = yearly * (years < 1 ? 1 : years);

    return _CalcCard(
      title: tr('Jajan'),
      subtitle: tr('Total uang jajan dalam sebulan dan setahun.'),
      icon: Icons.local_cafe_outlined,
      color: context.palette.warning,
      children: [
        _MoneyField(
          controller: _daily,
          label: tr('Jajan per hari'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _days,
          label: tr('Hari jajan per bulan'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _years,
          label: tr('Lama (tahun)'),
          onChanged: _refresh,
        ),
        _ResultBox(
          rows: [
            _ResultRow('Per bulan', formatRupiah(monthly), strong: true),
            _ResultRow('Per tahun', formatRupiah(yearly)),
            _ResultRow('Total selama $years tahun', formatRupiah(total)),
          ],
        ),
      ],
    );
  }

  void _refresh(String _) => setState(() {});
}

class _SplitBillCard extends StatefulWidget {
  const _SplitBillCard();

  @override
  State<_SplitBillCard> createState() => _SplitBillCardState();
}

class _SplitBillCardState extends State<_SplitBillCard> {
  final _total = TextEditingController();
  final _people = TextEditingController(text: '2');
  final _tax = TextEditingController(text: '0');

  @override
  void dispose() {
    _total.dispose();
    _people.dispose();
    _tax.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = parseAmount(_total.text);
    final people = parseAmount(_people.text);
    final tax = parseDecimal(_tax.text);
    final count = people < 1 ? 1 : people;
    final withTax = (total * (1 + tax / 100)).round();
    final perPerson = splitPerPerson(
      total: total,
      people: count,
      taxPercent: tax,
    );

    return _CalcCard(
      title: tr('Split Bill'),
      subtitle: tr('Bagi tagihan rata ke semua orang.'),
      icon: Icons.groups_outlined,
      color: context.palette.primary,
      children: [
        _MoneyField(
          controller: _total,
          label: tr('Total tagihan'),
          onChanged: _refresh,
        ),
        _NumberField(
          controller: _people,
          label: tr('Jumlah orang'),
          onChanged: _refresh,
        ),
        _PercentField(
          controller: _tax,
          label: tr('Pajak & layanan (%)'),
          onChanged: _refresh,
        ),
        _ResultBox(
          rows: [
            _ResultRow('Total setelah pajak', formatRupiah(withTax)),
            _ResultRow(
              'Bayar per orang ($count orang)',
              formatRupiah(perPerson),
              strong: true,
            ),
          ],
        ),
      ],
    );
  }

  void _refresh(String _) => setState(() {});
}

class _CalcCard extends StatelessWidget {
  const _CalcCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.children,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IdentityAvatar(icon: icon, color: color, size: 36),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(subtitle, style: text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _ResultBox extends StatelessWidget {
  const _ResultBox({required this.rows});

  final List<_ResultRow> rows;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow(this.label, this.value, {this.strong = false, this.color});

  final String label;
  final String value;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: text.bodySmall)),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: (strong ? text.titleMedium : text.bodyMedium)?.copyWith(
              color: color ?? (strong ? palette.textPrimary : null),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _MoneyField extends StatelessWidget {
  const _MoneyField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: TextInputType.number,
      inputFormatters: const [RupiahInputFormatter()],
      decoration: InputDecoration(labelText: label, prefixText: 'Rp '),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label),
    );
  }
}

class _PercentField extends StatelessWidget {
  const _PercentField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(labelText: label, suffixText: '%'),
    );
  }
}
