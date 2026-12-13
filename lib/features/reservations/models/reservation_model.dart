class ReservationModel {
  final String bookingCode;
  final String route;
  final String departureTime;
  final int seatNo;
  final int amountEtb;
  final String status;

  const ReservationModel({
    required this.bookingCode,
    required this.route,
    required this.departureTime,
    required this.seatNo,
    required this.amountEtb,
    required this.status,
  });
}
