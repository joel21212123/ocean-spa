import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/features/appointments/presentation/appointment_filters.dart';
void main(){
  test('reserva confirmada no significa pago',(){
    final row={'status':'confirmed','payment':{'paid':false}};
    expect(AppointmentFilter.confirmed.matches(row),isTrue);
    expect(AppointmentFilter.onlinePaid.matches(row),isFalse);
    expect(AppointmentFilter.localPaid.matches(row),isFalse);
  });
  test('pago y atención son dimensiones distintas',(){
    final row={'status':'cancelled','payment':{'paid':true,'provider':'culqi'}};
    expect(AppointmentFilter.cancelled.matches(row),isTrue);
    expect(AppointmentFilter.onlinePaid.matches(row),isTrue);
  });
  test('intento incierto no se presenta como pagado',(){
    final row={'status':'confirmed','payment':{'paid':false,'attemptState':'unknown'}};
    expect(AppointmentFilter.review.matches(row),isTrue);
    expect(AppointmentFilter.pendingPayment.matches(row),isFalse);
  });
}
