import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/buttons.dart';
import '../../../core/design/destination_landscape.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/motion.dart';
import '../../booking/application/booking_controller.dart';
import '../../booking/domain/booking_draft.dart';
import '../../flight_search/presentation/flight_ticket.dart';
import '../data/payment_repository.dart';
import '../domain/receipt.dart';
import 'ticket_screen.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key});
  static void open(BuildContext context) {
    if (GoRouter.maybeOf(context) != null) {
      context.push('/checkout');
      return;
    }
    final scope = ProviderScope.containerOf(context, listen: false);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => UncontrolledProviderScope(
          container: scope,
          child: const PaymentScreen(),
        ),
      ),
    );
  }

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  PaymentStage stage = PaymentStage.pending;
  PaymentMethod? method;
  PaymentRequest? request;
  bool failNext =
      kDebugMode && const bool.fromEnvironment('AERVIA_FAIL_FIRST_PAYMENT');
  String explanation = '';
  bool uncertain = false;
  Future<void> submit(BookingDraft d) async {
    if (stage == PaymentStage.processing || method == null) return;
    final repo = ref.read(paymentRepositoryProvider);
    request ??= (
      key: newDraftId(),
      method: method!,
      simulateSuccess: !failNext,
    );
    failNext = false;
    setState(() => stage = PaymentStage.processing);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      // A lost response may have committed before the user returned to checkout.
      final ticket =
          await repo.read(d.id).timeout(const Duration(seconds: 15)) ??
          await repo.submit(d, request!);
      if (!mounted) return;
      if (ticket == null) {
        request = null;
        uncertain = false;
        explanation = 'Metode demo mengembalikan hasil gagal. Data perjalanan Anda tetap tersimpan.';
        setState(() => stage = PaymentStage.failed);
        return;
      }
      stage = PaymentStage.successful;
      ref.invalidate(latestTicketProvider);
      ref.invalidate(tripsProvider);
      ref.invalidate(ticketProvider(d.id));
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/confirmation/${ticket.id}');
        ref.invalidate(bookingProvider);
      } else {
        final scope = ProviderScope.containerOf(context, listen: false);
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (_) => UncontrolledProviderScope(
              container: scope,
              child: TicketScreen(id: ticket.id),
            ),
          ),
        );
        ref.invalidate(bookingProvider);
      }
    } on CheckoutProblem catch (e) {
      if (!mounted) return;
      request = null;
      uncertain = false;
      explanation = e.message;
      setState(() => stage = PaymentStage.failed);
    } catch (_) {
      if (!mounted) return;
      uncertain = true;
      explanation = 'Status belum dapat diperiksa. Sambungkan kembali lalu periksa percobaan yang sama.';
      setState(() => stage = PaymentStage.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(bookingProvider);
    if (d == null || d.step != BookingStep.review) {
      return Scaffold(
        body: Center(
          child: AerviaButton(
            'Kembali ke beranda',
            onPressed: () => ticketHome(context),
          ),
        ),
      );
    }
    final busy = stage == PaymentStage.processing;
    final route = d.legs.first.flight;
    final body = switch (stage) {
      PaymentStage.pending => DesignColumn(
        gap: 16,
        children: [
          _AmountHeader(
            route: '${route.origin} → ${route.destination}',
            amount: d.price.total,
            count: d.count,
            roundTrip: d.legs.length == 2,
          ),
          const SectionHeader('Metode pembayaran'),
          for (final m in PaymentMethod.values)
            Semantics(
              selected: method == m,
              button: true,
              child: Material(
                color: method == m ? context.ink.tint : context.colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: method == m
                        ? context.colors.primary
                        : context.ink.line,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => method = m),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(switch (m) {
                          PaymentMethod.qris => Icons.qr_code_2,
                          PaymentMethod.virtualAccount =>
                            Icons.account_balance_outlined,
                          PaymentMethod.wallet =>
                            Icons.account_balance_wallet_outlined,
                          PaymentMethod.card => Icons.credit_card,
                        }, color: context.colors.primary),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(m.label, style: context.type.titleMedium),
                        ),
                        Icon(
                          method == m
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: method == m
                              ? context.colors.primary
                              : context.ink.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Text(
            'Simulasi demo tanpa tagihan atau data pembayaran.',
            style: context.type.bodySmall,
          ),
          AerviaButton(
            'Mulai simulasi',
            onPressed: method == null ? null : () => submit(d),
          ),
        ],
      ),
      PaymentStage.processing || PaymentStage.successful => Semantics(
        liveRegion: true,
        child: DesignColumn(
          gap: 24,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: DestinationLandscape(
                height: null,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: DesignColumn(
                    gap: 16,
                    children: [
                      Text(
                        'Aervia',
                        style: context.type.titleLarge!.copyWith(
                          color: Aviation.white,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        '${route.origin}   →   ${route.destination}',
                        style: context.type.headlineMedium!.copyWith(
                          color: Aviation.white,
                        ),
                      ),
                      const FlightPath(color: Aviation.white),
                    ],
                  ),
                ),
              ),
            ),
            Text(
              'Memproses pemesanan',
              textAlign: TextAlign.center,
              style: context.type.headlineMedium,
            ),
            Text(
              'Memeriksa harga, kursi, dan hasil simulasi.',
              textAlign: TextAlign.center,
              style: context.type.bodyMedium,
            ),
          ],
        ),
      ),
      PaymentStage.failed => Reveal(
        child: DesignColumn(
          gap: 20,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Icon(
                uncertain ? Icons.sync_outlined : Icons.error_outline,
                size: 48,
                color: context.ink.warning,
              ),
            ),
            Text(
              uncertain ? 'Hasil belum tersedia' : 'Simulasi belum berhasil',
              style: context.type.headlineMedium,
            ),
            Text(explanation),
            SurfaceCard(
              child: DesignColumn(
                children: [
                  Text('Referensi draf', style: context.type.labelMedium),
                  Text(
                    d.id.substring(0, 8).toUpperCase(),
                    style: context.type.titleLarge,
                  ),
                  Text('${method!.label} · ${rupiah(d.price.total)}'),
                ],
              ),
            ),
            AerviaButton(
              uncertain ? 'Periksa status' : 'Coba lagi',
              onPressed: () => submit(d),
            ),
            if (!uncertain)
              AerviaButton(
                'Ganti metode',
                kind: ButtonKind.secondary,
                onPressed: () => setState(() => stage = PaymentStage.pending),
              ),
            TextButton(
              onPressed: () => returnReview(context),
              child: const Text('Kembali ke ringkasan'),
            ),
          ],
        ),
      ),
    };
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !busy,
          title: const Text('Pembayaran demo'),
        ),
        body: SafeArea(
          child: ContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [body],
            ),
          ),
        ),
      ),
    );
  }

  void returnReview(BuildContext context) {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      context.go('/booking/review');
    }
  }
}

class _AmountHeader extends StatelessWidget {
  const _AmountHeader({
    required this.route,
    required this.amount,
    required this.count,
    required this.roundTrip,
  });
  final String route;
  final int amount, count;
  final bool roundTrip;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: RadarSurface(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: DesignColumn(
          children: [
            Text(
              'Total simulasi',
              style: context.type.labelLarge?.copyWith(color: Aviation.sky),
            ),
            Text(
              rupiah(amount),
              style: context.type.headlineMedium?.copyWith(
                color: Aviation.white,
              ),
            ),
            Text(
              '$route · $count penumpang · ${roundTrip ? 'Pulang-pergi' : 'Sekali jalan'}',
              style: context.type.bodySmall?.copyWith(color: Aviation.white),
            ),
          ],
        ),
      ),
    ),
  );
}
