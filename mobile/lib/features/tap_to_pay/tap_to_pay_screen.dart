import 'package:material_ui/material_ui.dart';

import '../../core/tap_to_pay_service.dart';

/// Tap to Pay on iPhone settings: shows whether this phone is ready (with a
/// progress indicator while it's being configured), lets staff turn it on
/// outside of checkout, and reopens Apple's "how to use" education.
/// Apple requirements 3.6, 3.9.1 and 4.3.
class TapToPayScreen extends StatefulWidget {
  const TapToPayScreen({super.key});

  @override
  State<TapToPayScreen> createState() => _TapToPayScreenState();
}

class _TapToPayScreenState extends State<TapToPayScreen> {
  final _ttp = TapToPayService.instance;
  bool _busy = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    _ttp.refresh();
  }

  Future<void> _enable() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    await _ttp.enable();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _howTo() async {
    final shown = await _ttp.showEducation();
    if (!shown && mounted) {
      setState(() => _note = 'Apple\'s Tap to Pay on iPhone guide needs iOS 18 or later. '
          'To take a payment: tap "Tap to Pay on iPhone", then have the customer hold their card, '
          'phone or watch near the top of this iPhone until a check mark appears.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tap to Pay on iPhone')),
      body: ListenableBuilder(
        listenable: _ttp,
        builder: (context, _) {
          final status = _ttp.status;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Accept contactless credit and debit cards, Apple Pay and other digital wallets '
                  'right on this iPhone. No extra hardware needed.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                _StatusCard(status: status, error: _ttp.errorMessage),
                const SizedBox(height: 24),
                if (status == TapToPayStatus.notEnabled || status == TapToPayStatus.error)
                  FilledButton(
                    onPressed: _busy ? null : _enable,
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Turn On Tap to Pay on iPhone'),
                  ),
                if (status == TapToPayStatus.notEnabled) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'You\'ll be asked to accept Apple\'s Tap to Pay on iPhone terms. '
                    'If you\'re not the account administrator, ask the event organizer to turn it on.',
                    style: TextStyle(fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: _howTo,
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                  child: const Text('How to Use Tap to Pay on iPhone'),
                ),
                if (_note != null) ...[
                  const SizedBox(height: 16),
                  Text(_note!, textAlign: TextAlign.center),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final TapToPayStatus status;
  final String? error;
  const _StatusCard({required this.status, this.error});

  @override
  Widget build(BuildContext context) {
    final (Widget leading, String title, String detail) = switch (status) {
      TapToPayStatus.ready => (
          const Icon(Icons.check_circle, color: Colors.green, size: 32),
          'Ready',
          'This iPhone is ready to take payments.',
        ),
      TapToPayStatus.preparing => (
          const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
          'Getting ready...',
          'Tap to Pay on iPhone is being set up on this iPhone. It isn\'t ready to take payments yet. '
              'This can take a minute; keep the app open and connected to the internet.',
        ),
      TapToPayStatus.notEnabled => (
          const Icon(Icons.info_outline, size: 32),
          'Not turned on',
          'Turn on Tap to Pay on iPhone to take card payments on this iPhone.',
        ),
      TapToPayStatus.unsupported => (
          const Icon(Icons.block, size: 32),
          'Not available',
          'This phone can\'t use Tap to Pay on iPhone (it needs an iPhone XS or later). You can still take cash.',
        ),
      TapToPayStatus.error => (
          const Icon(Icons.error_outline, color: Colors.red, size: 32),
          'Problem',
          error ?? 'Something went wrong. Try again.',
        ),
      TapToPayStatus.unknown => (
          const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
          'Checking...',
          'Checking Tap to Pay on iPhone on this iPhone.',
        ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(detail),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
