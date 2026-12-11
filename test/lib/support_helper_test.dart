import 'package:test/test.dart';
import 'package:tos_der_leng_api/support_helper.dart';

void main() {
  test('refund questions get the refund policy', () {
    final reply = conciergeReply('How do I get a refund?');
    expect(reply.topic, 'refund');
    expect(reply.needsAgent, isFalse);
  });

  test('matching ignores capital letters', () {
    expect(conciergeReply('REFUND PLEASE').topic, 'refund');
  });

  test('the first matching topic wins', () {
    expect(conciergeReply('refund for my ticket').topic, 'refund');
  });

  test('payment, ticket, seat and promo questions find their topic', () {
    expect(conciergeReply('my payment failed').topic, 'payment');
    expect(conciergeReply('where is my ticket').topic, 'ticket');
    expect(conciergeReply('my seat hold expired').topic, 'transport');
    expect(conciergeReply('promo code not working').topic, 'promo');
  });

  test('hotel questions are passed to a person', () {
    final reply = conciergeReply('hotel room');
    expect(reply.topic, 'hotel');
    expect(reply.needsAgent, isTrue);
  });

  test('greetings are recognised', () {
    expect(conciergeReply('hello').topic, 'greeting');
  });

  test('whole words only: "this" does not count as "hi"', () {
    expect(conciergeReply('this is unclear').topic, 'general');
  });

  test('unknown questions are saved for a person', () {
    final reply = conciergeReply('qwerty');
    expect(reply.topic, 'general');
    expect(reply.needsAgent, isTrue);
  });
}
