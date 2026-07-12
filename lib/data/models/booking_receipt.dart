class BookingReceipt {
  const BookingReceipt({
    required this.bookingId,
    required this.destinationName,
    required this.location,
    required this.startDate,
    required this.endDate,
    required this.days,
    required this.lines,
    required this.total,
  });

  final String bookingId;
  final String destinationName;
  final String location;
  final DateTime startDate;
  final DateTime endDate;
  final int days;
  final List<BookingLine> lines;
  final int total;
}

class BookingLine {
  const BookingLine({required this.label, required this.price});

  final String label;
  final int price;
}
