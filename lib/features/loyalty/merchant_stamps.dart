import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import '../../core/money.dart';
import '../../core/presentation.dart';

const _ink = Color(0xFF40202D);
const _accent = Color(0xFFB62651);
const _space = SizedBox(height: 16);

String _message(Object e) => e is PostgrestException && e.code == 'P0001'
    ? e.message
    : 'İşlem doğrulanamadı. Bağlantını kontrol edip tekrar dene.';

num? _readAmount(String? input) {
  final value = (input ?? '').trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{1,6}(\.\d{1,2})?$').hasMatch(value)) return null;
  return num.tryParse(value);
}

class StampCashierLink extends StatelessWidget {
  const StampCashierLink({
    super.key,
    required this.businessId,
    required this.businessName,
  });
  final String businessId, businessName;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StampCashierPage(
            businessId: businessId,
            businessName: businessName,
          ),
        ),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Color(0xffffe5ee),
              foregroundColor: _accent,
              child: Icon(Icons.loyalty_outlined),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kasada sadakat kartı',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                  Text(
                    'Damga ver veya ödül teslim et',
                    style: TextStyle(color: Color(0xff75505e), fontSize: 13),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: _accent),
          ],
        ),
      ),
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner(this.store, this.title, this.detail, this.icon);
  final String store, title, detail;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xff4b1930), Color(0xffb62651)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(24),
    ),
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xffffddb1), size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                store,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 22,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          detail,
          style: const TextStyle(
            color: Color(0xffffe9ee),
            fontSize: 14,
            height: 1.45,
          ),
        ),
      ],
    ),
  );
}

class _Fields extends StatelessWidget {
  const _Fields(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class MerchantStampsPage extends StatefulWidget {
  const MerchantStampsPage({
    super.key,
    required this.businessId,
    required this.businessName,
  });
  final String businessId, businessName;
  @override
  State<MerchantStampsPage> createState() => _MerchantStampsPageState();
}

class _MerchantStampsPageState extends State<MerchantStampsPage> {
  final _reward = TextEditingController(), _minimum = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _loading = true, _saving = false, _enabled = false;
  int _goal = 6;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reward.dispose();
    _minimum.dispose();
    super.dispose();
  }

  void _apply(Map data) {
    _enabled = data['enabled'] as bool;
    _goal = data['goal'] as int;
    _reward.text = data['reward'] as String;
    _minimum.text = (data['minimum'] as num)
        .toStringAsFixed(2)
        .replaceAll('.', ',');
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await Backend.client.rpc(
        'stamp_program',
        params: {'p_business_id': widget.businessId},
      );
      if (mounted) _apply(data);
    } catch (e) {
      if (mounted) _error = _message(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final data = await Backend.client.rpc(
        'save_stamp_program',
        params: {
          'p_business_id': widget.businessId,
          'p_enabled': _enabled,
          'p_goal': _goal,
          'p_reward': _reward.text.trim(),
          'p_minimum': _readAmount(_minimum.text),
        },
      );
      if (!mounted) return;
      _apply(data);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _enabled ? 'Sadakat kartı yayında.' : 'Damga kazanımı kapalı.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_message(e))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sadakat kartı')),
    bottomNavigationBar: _loading || _error != null
        ? null
        : SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Kaydediliyor…' : 'Kaydet'),
              ),
            ),
          ),
    body: SafeArea(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? PageNotice(
              icon: Icons.cloud_off_rounded,
              title: 'Kart yüklenemedi',
              body: _error!,
              action: FilledButton(
                onPressed: _load,
                child: const Text('Yeniden dene'),
              ),
            )
          : AbsorbPointer(
              absorbing: _saving,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ValueListenableBuilder(
                        valueListenable: _reward,
                        builder: (_, value, _) => _Banner(
                          widget.businessName,
                          '$_goal damgaya 1 ödül',
                          value.text.trim().isEmpty
                              ? 'Ödülünü aşağıdan seç.'
                              : value.text.trim(),
                          Icons.card_giftcard_rounded,
                        ),
                      ),
                      _space,
                      StampCashierLink(
                        businessId: widget.businessId,
                        businessName: widget.businessName,
                      ),
                      _space,
                      _Fields([
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Damga kazanımı',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: _ink,
                                ),
                              ),
                            ),
                            Switch(
                              value: _enabled,
                              onChanged: (v) => setState(() => _enabled = v),
                            ),
                          ],
                        ),
                        Text(
                          _enabled
                              ? 'Tamamlanan her uygun internet siparişi otomatik olarak 1 damga kazandırır. Mağazada müşteri kodunu kullan.'
                              : 'Kapalıyken yeni damga verilmez. Biriken damgalar korunur ve kazanılan ödüller teslim edilebilir.',
                        ),
                        const Divider(height: 32),
                        const Text(
                          'Ödül için gereken damga',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton.filledTonal(
                              tooltip: 'Damga sayısını azalt',
                              onPressed: _goal <= 2
                                  ? null
                                  : () => setState(() => _goal--),
                              icon: const Icon(Icons.remove),
                            ),
                            Text(
                              '$_goal',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 25,
                                color: _accent,
                              ),
                            ),
                            IconButton.filledTonal(
                              tooltip: 'Damga sayısını artır',
                              onPressed: _goal >= 20
                                  ? null
                                  : () => setState(() => _goal++),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                        _space,
                        TextFormField(
                          controller: _reward,
                          maxLength: 80,
                          maxLines: 2,
                          minLines: 1,
                          decoration: const InputDecoration(
                            labelText: 'Ödül',
                            hintText: 'Kendi ödülünü yaz',
                            errorMaxLines: 3,
                          ),
                          validator: (v) => (v ?? '').trim().length < 2
                              ? 'En az iki karakterlik bir ödül gir.'
                              : null,
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final preset in [
                              'Bir top dondurma',
                              'Bir kahve',
                              'Mini waffle',
                            ])
                              ActionChip(
                                label: Text(preset),
                                onPressed: () => _reward.text = preset,
                              ),
                          ],
                        ),
                        _space,
                        TextFormField(
                          controller: _minimum,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'En az harcama',
                            suffixText: '₺',
                            helperText: 'Alt sınır yoksa 0 yaz.',
                            errorMaxLines: 3,
                          ),
                          validator: (v) => _readAmount(v) == null
                              ? '0 ile 999.999,99 ₺ arasında bir tutar gir.'
                              : null,
                        ),
                      ]),
                      _space,
                      const Text(
                        'Yeni koşullar, damga biriktirmeye başlamış müşterilerin bir sonraki kartında geçerli olur.',
                        style: TextStyle(color: Color(0xff705260), height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    ),
  );
}

class StampCashierPage extends StatefulWidget {
  const StampCashierPage({
    super.key,
    required this.businessId,
    required this.businessName,
  });
  final String businessId, businessName;
  @override
  State<StampCashierPage> createState() => _StampCashierPageState();
}

class _StampCashierPageState extends State<StampCashierPage> {
  final _code = TextEditingController(), _amount = TextEditingController();
  final _form = GlobalKey<FormState>();
  Map<String, dynamic>? _transaction;
  String? _error;
  bool _busy = false, _done = false;
  @override
  void dispose() {
    _code.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _reset() {
    _form.currentState?.reset();
    _code.clear();
    _amount.clear();
    setState(() {
      _error = null;
      _transaction = null;
      _done = false;
    });
  }

  Future<void> _submit() async {
    if (_busy || _done || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final confirm = _transaction != null;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await Backend.client.rpc(
        confirm ? 'use_stamp_code' : 'inspect_stamp_code',
        params: {
          'p_business_id': widget.businessId,
          'p_code': _code.text,
          if (confirm)
            'p_amount': _transaction!['action'] == 'redeem'
                ? 0
                : _readAmount(_amount.text),
        },
      );
      final result = Map<String, dynamic>.from(response as Map);
      if (!['stamp', 'redeem'].contains(result['action']) ||
          result['reward'] is! String) {
        throw const FormatException();
      }
      if (!mounted) return;
      setState(() {
        _transaction = result;
        _done = confirm;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = confirm && e is! PostgrestException
              ? 'İşlem sonucu alınamadı. Müşterinin kartını kontrol et.'
              : _message(e),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = _transaction;
    final redeem = tx?['action'] == 'redeem';
    final minimum = (tx?['minimum'] as num?) ?? 0;
    final earned = tx?['earned'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Kasa işlemi')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: _done
              ? PageNotice(
                  icon: Icons.check_circle_rounded,
                  title: redeem
                      ? 'Ödül teslim edildi'
                      : earned
                      ? 'Ödül kazanıldı'
                      : 'Damga eklendi',
                  body: redeem || earned
                      ? tx!['reward'] as String
                      : 'Kartta ${tx!['progress']} / ${tx['goal']} damga var.',
                  action: FilledButton(
                    onPressed: _reset,
                    child: const Text('Yeni işlem'),
                  ),
                )
              : Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Banner(
                        widget.businessName,
                        tx == null
                            ? 'Müşteri kodu'
                            : redeem
                            ? 'Ödül teslimi'
                            : 'Mağaza alışverişi',
                        tx == null
                            ? 'Müşterinin kartındaki 8 haneli kodu gir. Kod 5 dakika geçerlidir.'
                            : tx['reward'] as String,
                        tx == null
                            ? Icons.dialpad_rounded
                            : redeem
                            ? Icons.card_giftcard_rounded
                            : Icons.local_mall_outlined,
                      ),
                      _space,
                      _Fields([
                        if (tx == null)
                          TextFormField(
                            key: const ValueKey('code'),
                            controller: _code,
                            readOnly: _busy,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(8),
                            ],
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              letterSpacing: 3,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                            decoration: const InputDecoration(
                              hintText: '00000000',
                              errorMaxLines: 3,
                            ),
                            validator: (v) =>
                                v?.length == 8 ? null : '8 haneli kodu gir.',
                            onFieldSubmitted: (_) => _submit(),
                          )
                        else ...[
                          Text(
                            'Kod  ·  ${_code.text}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _ink,
                            ),
                          ),
                          const Divider(height: 28),
                          if (redeem)
                            const Text(
                              'Ödülü müşteriye teslim ettikten sonra onayla. Bu işlem geri alınamaz.',
                            )
                          else ...[
                            Text(
                              'Kartta ${tx['progress']} / ${tx['goal']} damga var.',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Yalnızca kasadan yapılan satışlar için damga ver. İnternet siparişleri otomatik işlenir.',
                            ),
                            _space,
                            TextFormField(
                              key: const ValueKey('amount'),
                              controller: _amount,
                              readOnly: _busy,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Satış tutarı',
                                suffixText: '₺',
                                helperText: minimum > 0
                                    ? 'En az ${formatLira(minimum)}'
                                    : null,
                                errorMaxLines: 3,
                              ),
                              validator: (v) {
                                final amount = _readAmount(v);
                                if (amount == null || amount <= 0) {
                                  return 'Geçerli bir satış tutarı gir.';
                                }
                                if (amount < minimum) {
                                  return 'En az ${formatLira(minimum)} gerekiyor.';
                                }
                                return null;
                              },
                            ),
                          ],
                        ],
                        if (_error != null) ...[
                          _space,
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ],
                        _space,
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Text(
                            _busy
                                ? 'İşleniyor…'
                                : tx == null
                                ? 'Kodu kontrol et'
                                : redeem
                                ? 'Ödülü teslim ettim'
                                : 'Damga ver',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (tx != null)
                          TextButton(
                            onPressed: _busy ? null : _reset,
                            child: const Text('Vazgeç'),
                          ),
                      ]),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
