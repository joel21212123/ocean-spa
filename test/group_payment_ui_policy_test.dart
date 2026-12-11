import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/features/cart/group_payment_ui_policy.dart';

Map<String,dynamic> item([Map<String,dynamic> overrides=const {}]) => {
  'status':'confirmed','total':3000,
  'payment':{'paid':false,'paymentStatus':null,'locked':false,'attemptState':null,'disputed':false,...overrides},
};
void main() {
  test('group checkout fails closed for unknown status or incomplete items', () {
    final items=[item(),item()];
    expect(groupCanStartOnline(items,{'state':'none','can_start':true}),isTrue);
    expect(groupCanStartOnline(items,{'state':'unknown','can_start':false}),isFalse);
    expect(groupCanStartOnline(items,{'state':'unknown','can_start':true}),isFalse);
    expect(groupCanStartOnline(items,{'error':true,'can_start':true}),isFalse);
    expect(groupCanStartOnline([item()],{'can_start':true}),isFalse);
  });
  test('cannot combine individual payments or unresolved attempts', () {
    final status={'state':'none','can_start':true};
    expect(groupCanStartOnline([item(),item({'paid':true})],status),isFalse);
    expect(groupCanStartOnline([item(),item({'attemptState':'unknown'})],status),isFalse);
    expect(groupCanStartOnline([item(),item({'disputed':true})],status),isFalse);
    expect(groupCanStartOnline([item(),item({'paymentStatus':'refunded'})],status),isFalse);
  });
  test('can open only own ready grouped attempt and never an unknown group', () {
    final rows=[item({'groupActive':true,'locked':true,'attemptState':'ready'}),
      item({'groupActive':true,'locked':true,'attemptState':'ready'})];
    expect(groupCanStartOnline(rows,{'state':'ready','can_start':true}),isTrue);
    expect(groupCanStartOnline(rows,{'state':'unknown','can_start':false}),isFalse);
    expect(groupOnlineLabel({'state':'unknown'}),contains('No repitas'));
    expect(groupOnlineLabel({'state':'paid','mode':'test'}),contains('ningún cobro real'));
  });
}
