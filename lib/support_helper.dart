class SupportReply {
  const SupportReply(this.topic, this.text, {this.needsAgent = false});

  final String topic;
  final String text;
  final bool needsAgent;
}

SupportReply conciergeReply(String message) {
  final words = RegExp(
    r"[a-z']+",
  ).allMatches(message.toLowerCase()).map((m) => m.group(0)!).toSet();
  bool mentions(List<String> terms) => terms.any(words.contains);

  if (mentions(['refund', 'refunds', 'cancel', 'cancelled', 'cancellation'])) {
    return const SupportReply(
      'refund',
      'You can cancel an upcoming booking from the Bookings screen. The '
          'refund is 100% if you cancel more than 48 hours before it starts, '
          '50% inside 48 hours, and none once it has started. You can follow '
          'it under Refund status.',
    );
  }
  if (mentions(['pay', 'payment', 'paid', 'khqr', 'aba', 'charged'])) {
    return const SupportReply(
      'payment',
      'KHQR codes expire 10 minutes after they are created. If a payment '
          'failed, create a new QR code from your order. If money left your '
          'account but you have no booking, send us your order number and we '
          'will look into it.',
    );
  }
  if (mentions(['ticket', 'tickets', 'qr', 'boarding'])) {
    return const SupportReply(
      'ticket',
      'Your ticket and QR code are in Bookings: open the booking and choose '
          'Ticket. Show the code to staff at check-in. Each ticket can only '
          'be scanned once, and cancelled bookings have no ticket.',
    );
  }
  if (mentions(['seat', 'seats', 'bus', 'train', 'ferry', 'van'])) {
    return const SupportReply(
      'transport',
      'Seats are held for 10 minutes while you check out. If the timer runs '
          'out, hold the seats again before paying. Paid seats are released '
          'if you cancel the booking.',
    );
  }
  if (mentions(['hotel', 'room', 'rooms', 'stay'])) {
    return const SupportReply(
      'hotel',
      'Room availability depends on your dates, so check availability before '
          'you book. To change an existing hotel booking, send us the booking '
          'number and the new dates.',
      needsAgent: true,
    );
  }
  if (mentions(['promo', 'code', 'discount', 'voucher', 'coupon'])) {
    return const SupportReply(
      'promo',
      'Enter your promo code when you create your order. The discount '
          'applies to the whole order total. Codes that are expired or '
          'switched off are rejected.',
    );
  }
  if (mentions(['hello', 'hi', 'hey', 'hola'])) {
    return const SupportReply(
      'greeting',
      'Hello! I am the Tos Der Leng concierge. Ask me about bookings, '
          'tickets, payments, refunds, seats or promo codes.',
    );
  }

  return const SupportReply(
    'general',
    'Thanks for your message. I could not find an instant answer, so it has '
        'been saved for the Tos Der Leng team to follow up. For a booking '
        'problem, include your booking number.',
    needsAgent: true,
  );
}

Map<String, dynamic> messageToJson(Map<String, dynamic> m) {
  return {
    'id': m['messageId'],
    'sender': m['sender'],
    'text': m['text'],
    'topic': m['topic'],
    'createdAt': (m['createdAt'] as DateTime).toIso8601String(),
  };
}
