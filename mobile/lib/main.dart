import 'package:material_ui/material_ui.dart';
import 'features/events/event_picker_screen.dart';
import 'core/staff_session.dart';
import 'core/tap_to_pay_service.dart';
import 'features/tap_to_pay/tap_to_pay_intro.dart';
import 'features/tap_to_pay/tap_to_pay_screen.dart';
import 'features/history/history_screen.dart';
import 'features/staff/pin_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StaffSession.instance.load();
  // Warm up Tap to Pay on iPhone at launch and on every return to the
  // foreground (Apple requirements 1.5 / 5.6).
  TapToPayService.instance.start();
  runApp(const CcdRaffleApp());
}

class CcdRaffleApp extends StatelessWidget {
  const CcdRaffleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cars & Coffee Darien',
      theme: ThemeData(
        colorSchemeSeed: Colors.deepOrange,
        useMaterial3: true,
      ),
      // No staff PIN on this phone yet (or the server rejected it): ask first.
      home: ListenableBuilder(
        listenable: StaffSession.instance,
        builder: (_, _) => StaffSession.instance.hasPin ? const HomeScreen() : const PinScreen(),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) TapToPayIntro.maybeShow(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset('assets/logo.png', width: 160, height: 160),
            const SizedBox(height: 12),
            Text(
              'Cars & Coffee Darien',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 48),
            ElevatedButton.icon(
              icon: const Icon(Icons.confirmation_number),
              label: const Text('New Sale'),
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const EventPickerScreen(),
                ));
              },
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18)),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.history),
              label: const Text('History'),
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const HistoryScreen(),
                ));
              },
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18)),
            ),
            if (TapToPayService.instance.isIOS) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const TapToPayScreen(),
                )),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18)),
                child: const Text('Tap to Pay on iPhone'),
              ),
            ],
            const SizedBox(height: 32),
            TextButton.icon(
              icon: const Icon(Icons.lock_outline),
              label: const Text('Lock this phone'),
              onPressed: () => StaffSession.instance.clearPin(),
            ),
          ],
        ),
      ),
    );
  }
}
