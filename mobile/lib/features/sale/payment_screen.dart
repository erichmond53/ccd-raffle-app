import 'package:material_ui/material_ui.dart';
import 'package:square_mobile_payments_sdk/square_mobile_payments_sdk.dart';
import 'package:uuid/uuid.dart';
import '../../core/models/local_sale.dart';
import '../../core/models/sale_draft.dart';
import '../../core/square_payment_service.dart';
import '../../data/local_sales_db.dart';
import '../../data/sync_service.dart';
import 'success_screen.dart';

class PaymentScreen extends StatefulWidget {
  final SaleDraft draft;
  const PaymentScreen({super.key, required this.draft});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _square = SquarePaymentService();
  bool _charging = false;
  bool _recordingCash = false;
  String? _errorMessage;

  Future<void> _chargeCard() async {
    setState(() {
      _charging = true;
      _errorMessage = null;
    });

    try {
      final squarePaymentId = await _square.charge(amountCents: widget.draft.amountChargedCents);
      await _recordSaleAndProceed(squarePaymentId);
    } on PaymentError catch (e) {
      if (!mounted) return;
      setState(() {
        _charging = false;
        // A staff-initiated cancel isn't an error worth alarming over.
        _errorMessage = switch (e.code) {
          PaymentErrorCode.canceled => 'Cancelled.',
          // Seen 2026-12-09 with iOS screen recording on: Apple won't run
          // Tap to Pay while the screen is being recorded or mirrored.
          PaymentErrorCode.unsupportedMode =>
            'Tap to Pay can\'t start right now. If the screen is being recorded '
                'or mirrored (red dot at the top), stop it and tap Try Again.',
          _ => '${e.message}\n\n${_square.lastDiagnostics}',
        };
      });
    } on AuthorizeError catch (e) {
      if (!mounted) return;
      setState(() {
        _charging = false;
        _errorMessage = 'Could not authorize with Square: ${e.message}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _charging = false;
        _errorMessage = e.toString();
      });
    }
  }

  /// Cash has no hardware step (no card tap, no SDK confirmation) standing between
  /// a button press and a recorded sale, so an explicit "did you actually get the
  /// cash" confirmation is the only thing guarding against a mis-tap.
  Future<void> _confirmAndRecordCash() async {
    final total = widget.draft.amountChargedCents / 100;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Cash Payment'),
        content: Text('Confirm \$${total.toStringAsFixed(2)} received in cash?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _recordingCash = true);

    // No real Square charge exists for a cash sale, so there's nothing to key
    // idempotency on except a locally-generated id — see docs/api-contract.md.
    final cashPaymentId = 'CASH-${const Uuid().v4()}';
    await _recordSaleAndProceed(cashPaymentId, paymentMethod: 'cash');
  }

  /// The local row is written the instant the charge succeeds, before any
  /// network call — that row is the proof money was taken. Syncing it to
  /// WordPress is attempted right away but is best-effort: if it fails, the
  /// sale still shows up (as pending) in History, never lost.
  Future<void> _recordSaleAndProceed(String squarePaymentId, {String paymentMethod = 'card'}) async {
    final d = widget.draft;

    final sale = LocalSale(
      squarePaymentId: squarePaymentId,
      eventId: d.event.eventId,
      eventTitle: d.event.title,
      saleType: saleTypeToApiString(d.saleType),
      quantity: d.quantity,
      buyerFirstName: d.buyerFirstName,
      buyerLastName: d.buyerLastName,
      buyerPhone: d.buyerPhone,
      buyerEmail: d.buyerEmail,
      amountChargedCents: d.amountChargedCents,
      paymentMethod: paymentMethod,
      createdAt: DateTime.now(),
    );

    final stored = await LocalSalesDb.instance.insert(sale);
    final synced = await SyncService().syncOne(stored);

    final finalRow = synced
        ? await LocalSalesDb.instance.findByPaymentId(squarePaymentId) ?? stored
        : stored;

    if (!mounted) return;

    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => SuccessScreen(sale: finalRow),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final total = d.amountChargedCents / 100;

    return Scaffold(
      appBar: AppBar(title: const Text('Payment')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${d.quantity} ticket(s) — ${d.event.title}', textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('\$${total.toStringAsFixed(2)}', style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 40),
            if (_charging || _recordingCash)
              Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(_charging ? 'Hold card near the top of the phone...' : 'Recording cash sale...'),
                ],
              )
            else
              Column(
                children: [
                  const Icon(Icons.contactless, size: 64),
                  const SizedBox(height: 20),
                  if (_errorMessage != null) ...[
                    Text(_errorMessage!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                  ],
                  ElevatedButton(
                    onPressed: _chargeCard,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      child: Text(_errorMessage != null ? 'Try Again' : 'Charge Card'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('— or —'),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: _confirmAndRecordCash,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      child: Text('Cash'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
