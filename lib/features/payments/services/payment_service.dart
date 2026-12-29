import '../../../core/network/api_client.dart';
import '../../auth/services/auth_service.dart';

/// Supported mobile-money providers (`M-Pesa` intentionally excluded per spec).
enum MobileMoneyProvider {
  telebirr('TELEBIRR', 'Telebirr'),
  cbeBirr('CBE_BIRR', 'CBE Birr');

  final String apiValue;
  final String displayName;

  const MobileMoneyProvider(this.apiValue, this.displayName);
}

class PaymentInitResult {
  final String txRef;
  final int amountEtb;
  final String provider;
  final String status;
  final String? instructions;

  const PaymentInitResult({
    required this.txRef,
    required this.amountEtb,
    required this.provider,
    required this.status,
    this.instructions,
  });

  factory PaymentInitResult.fromJson(Map<String, dynamic> json) {
    final payment = json['payment'] is Map
        ? Map<String, dynamic>.from(json['payment'] as Map)
        : json;
    return PaymentInitResult(
      txRef: (payment['txRef'] ?? '').toString(),
      amountEtb: _toInt(payment['amountEtb'] ?? payment['amount']),
      provider: (payment['provider'] ?? 'TELEBIRR').toString(),
      status: (payment['status'] ?? 'Pending').toString(),
      instructions: json['instructions']?.toString(),
    );
  }
}

class PaymentStatusResult {
  final String txRef;
  final String status; // Pending | Paid | RefundPending | Refunded | Failed
  final int amountEtb;
  final String reservationStatus;
  final String bookingCode;
  final int seatNo;

  const PaymentStatusResult({
    required this.txRef,
    required this.status,
    required this.amountEtb,
    required this.reservationStatus,
    required this.bookingCode,
    required this.seatNo,
  });

  bool get isPaid => status == 'Paid';
  bool get isRefundPending => status == 'RefundPending';
  bool get isRefunded => status == 'Refunded';
  bool get isTerminal =>
      isPaid || isRefundPending || isRefunded || status == 'Failed';

  factory PaymentStatusResult.fromJson(Map<String, dynamic> json) {
    final res = json['reservation'] as Map?;
    return PaymentStatusResult(
      txRef: (json['txRef'] ?? '').toString(),
      status: (json['status'] ?? 'Pending').toString(),
      amountEtb: _toInt(json['amountEtb'] ?? json['amount']),
      reservationStatus: (res?['status'] ?? '').toString(),
      bookingCode: (res?['bookingCode'] ?? '').toString(),
      seatNo: _toInt(res?['seatNo']),
    );
  }
}

/// Read-only refund tracking item matching `GET /api/payments/refunds`.
class RefundItem {
  final String paymentId;
  final String txRef;
  final double amountEtb;
  final String status; // RefundPending | Refunded
  final int step; // 2 or 3
  final String bookingCode;
  final int seatNo;
  final String route;
  final String plateNo;

  const RefundItem({
    required this.paymentId,
    required this.txRef,
    required this.amountEtb,
    required this.status,
    required this.step,
    required this.bookingCode,
    required this.seatNo,
    this.route = '',
    this.plateNo = '',
  });

  bool get isCompleted => status == 'Refunded' || step >= 3;

  factory RefundItem.fromJson(Map<String, dynamic> json) {
    final res = json['reservation'] as Map?;
    final rawAmount = json['amountEtb'];
    final amount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '') ?? 0;

    return RefundItem(
      paymentId: (json['paymentId'] ?? '').toString(),
      txRef: (json['txRef'] ?? '').toString(),
      amountEtb: amount,
      status: (json['status'] ?? 'RefundPending').toString(),
      step: _toInt(json['step'], fallback: 2),
      bookingCode: (res?['bookingCode'] ?? '').toString(),
      seatNo: _toInt(res?['seatNo']),
      route: (res?['route'] ?? '').toString(),
      plateNo: (res?['plateNo'] ?? '').toString(),
    );
  }
}

/// Mobile Money payment & refund tracking service wired to `Safar_Backend`.
class PaymentService {
  final ApiClient? apiClient;

  const PaymentService({this.apiClient});

  /// Always sends `method: 'MobileMoney'` — Pay-at-Station is disabled.
  Future<PaymentInitResult> initiatePayment({
    required String reservationId,
    required MobileMoneyProvider provider,
    String? payerPhone,
    int fallbackFare = 0,
  }) async {
    final client = apiClient;
    if (client == null) {
      return PaymentInitResult(
        txRef: 'SFR-TX-DEMO-${DateTime.now().millisecondsSinceEpoch}',
        amountEtb: fallbackFare,
        provider: provider.apiValue,
        status: 'Pending',
      );
    }

    final body = <String, dynamic>{
      'reservationId': reservationId,
      'provider': provider.apiValue,
      'method': 'MobileMoney',
    };
    if (payerPhone != null && payerPhone.trim().isNotEmpty) {
      body['payerPhone'] = AuthService.normalizeEthiopianPhone(payerPhone);
    }

    final data = await client.post('/api/payments/initiate', body: body);
    return PaymentInitResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<PaymentStatusResult> fetchPaymentStatus(String txRef) async {
    final client = apiClient;
    if (client == null) {
      return PaymentStatusResult(
        txRef: txRef,
        status: 'Paid',
        amountEtb: 650,
        reservationStatus: 'Confirmed',
        bookingCode: 'SFR-4912',
        seatNo: 4,
      );
    }

    final data = await client.get('/api/payments/$txRef/status');
    return PaymentStatusResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Dev/sandbox helper: completes the simulated USSD/push prompt by triggering
  /// the backend's HMAC-signed webhook pipeline (`POST /api/payments/:txRef/simulate-confirm`).
  Future<void> simulateUssdConfirm({
    required String txRef,
    required MobileMoneyProvider provider,
    String decision = 'APPROVE',
    String? pin,
  }) async {
    final client = apiClient;
    if (client == null) return;

    await client.post(
      '/api/payments/$txRef/simulate-confirm',
      body: {
        'provider': provider.apiValue,
        'decision': decision,
        'pin': ?pin,
      },
    );
  }

  Future<List<RefundItem>> fetchRefunds() async {
    final client = apiClient;
    if (client == null) return const [];

    final data = await client.get('/api/payments/refunds');
    final list = data is List
        ? data
        : (data is Map && data['items'] is List ? data['items'] as List : const []);
    return list
        .whereType<Map>()
        .map((e) => RefundItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.round() ?? fallback;
  }
  return fallback;
}
