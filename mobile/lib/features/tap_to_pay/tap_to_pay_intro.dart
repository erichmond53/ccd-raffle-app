import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/tap_to_pay_service.dart';
import 'tap_to_pay_screen.dart';

/// One-time full-screen "Tap to Pay on iPhone is available" moment shown to
/// every eligible user (Apple requirements 3.1-3.3 / 6.2).
///
/// TODO before App Store launch: swap the text-only layout for the "Hero"
/// in-app banner from Apple's Tap to Pay on iPhone Marketing Toolkit.
class TapToPayIntro {
  static const _seenKey = 'ttp_intro_seen';

  /// Shows the intro once per install, on iPhones that can use Tap to Pay.
  static Future<void> maybeShow(BuildContext context) async {
    final ttp = TapToPayService.instance;
    if (!ttp.isIOS) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seenKey) ?? false) return;
    await ttp.refresh();
    if (ttp.status == TapToPayStatus.unsupported || ttp.status == TapToPayStatus.unknown) return;
    await prefs.setBool(_seenKey, true);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const _IntroPage(),
    ));
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage();

  @override
  Widget build(BuildContext context) {
    final ttp = TapToPayService.instance;
    final enabled = ttp.status == TapToPayStatus.ready || ttp.status == TapToPayStatus.preparing;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 48),
              Text(
                'Tap to Pay on iPhone',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              const Text(
                'Accept contactless payments right on your iPhone. No extra hardware needed.',
                style: TextStyle(fontSize: 18),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Take contactless credit and debit cards, Apple Pay and other digital wallets for raffle tickets.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),
              FilledButton(
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                onPressed: () async {
                  final nav = Navigator.of(context);
                  if (!enabled) await ttp.enable();
                  nav.pushReplacement(MaterialPageRoute(builder: (_) => const TapToPayScreen()));
                },
                child: Text(enabled ? 'Continue' : 'Turn On Tap to Pay on iPhone'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Not Now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
