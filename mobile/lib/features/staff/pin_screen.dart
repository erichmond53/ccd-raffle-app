import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models/sale_response.dart';
import '../../core/staff_session.dart';

/// Asks for the staff PIN and checks it against the server before saving it.
class PinScreen extends StatefulWidget {
  const PinScreen({super.key});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  final _controller = TextEditingController();
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _controller.text.trim();
    if (pin.length < 4) {
      setState(() => _error = 'Enter the staff PIN.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });

    final session = StaffSession.instance;
    final previous = session.pin;
    // Try the PIN against the server before keeping it.
    await session.savePinQuietly(pin);
    try {
      await ApiClient().getEvents();
      await session.savePin(pin);
    } on ApiException catch (e) {
      await session.savePinQuietly(previous);
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = e.code == 'invalid_staff_pin'
            ? 'That PIN is not right. Check with the event organizer.'
            : 'Could not reach the server: ${e.message}';
      });
    } catch (e) {
      await session.savePinQuietly(previous);
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'Could not reach the server. Check the connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              const SizedBox(height: 32),
              Image.asset('assets/logo.png', width: 120, height: 120),
              const SizedBox(height: 16),
              Text('Staff sign-in', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('Enter the staff PIN to sell raffle tickets.', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              TextField(
                controller: _controller,
                keyboardType: TextInputType.number,
                obscureText: true,
                autofocus: true,
                textAlign: TextAlign.center,
                maxLength: 12,
                decoration: const InputDecoration(labelText: 'Staff PIN', border: OutlineInputBorder()),
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _checking ? null : _submit,
                child: _checking
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
