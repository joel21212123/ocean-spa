import 'package:flutter/material.dart';

/// Encabezado de un paso. La numeración orienta sin modificar la reserva.
class OceanBookingStepHeading extends StatelessWidget {
  const OceanBookingStepHeading({required this.number, required this.title, super.key});

  final int number;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0xFFF2EAF0),
          shape: BoxShape.circle,
        ),
        child: Text(
          '$number',
          style: const TextStyle(color: Color(0xFF76546F), fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(title, style: const TextStyle(
          color: Color(0xFF362637), fontSize: 17, fontWeight: FontWeight.w600,
        )),
      ),
    ],
  );
}

/// Muestra simultáneamente las opciones reales de pago. No ejecuta cobros.
class OceanBookingPaymentOptions extends StatelessWidget {
  const OceanBookingPaymentOptions({
    required this.selectedIndex,
    required this.onSelected,
    required this.onContinue,
    this.allowOnline = true,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onContinue;
  final bool allowOnline;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('02  /  MÉTODO DE PAGO', style: TextStyle(
        color: Color(0xFF76546F), fontSize: 11, letterSpacing: 1.4,
        fontWeight: FontWeight.w700,
      )),
      const SizedBox(height: 12),
      Text('¿Cómo prefieres pagar?', style: Theme.of(context).textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w600, color: const Color(0xFF2B1029),
      )),
      const SizedBox(height: 8),
      const Text('Elige una opción antes de revisar tu reserva. Aún no se realizará ningún cobro.',
        style: TextStyle(color: Color(0xFF776D78), height: 1.5)),
      const SizedBox(height: 24),
      LayoutBuilder(builder: (context, box) {
        final options = [
          _PaymentOption(
            selected: selectedIndex == 0,
            onTap: () => onSelected(0),
            icon: Icons.storefront_outlined,
            title: 'Pagar en el local',
            description: 'Confirma tu horario y paga al asistir al establecimiento.',
            caption: 'HOY · S/ 0.00',
          ),
          if (allowOnline) _PaymentOption(
            selected: selectedIndex == 1,
            onTap: () => onSelected(1),
            icon: Icons.credit_card_outlined,
            title: 'Pagar online',
            description: 'Revisa el total y la disponibilidad del proveedor antes de pagar.',
            caption: 'PAGO ELECTRÓNICO',
          ),
        ];
        if (options.length == 1) {
          return options.single;
        }
        if (box.maxWidth >= 650) {
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: options[0]),
              const SizedBox(width: 16),
              Expanded(child: options[1]),
            ]),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          options[0],
          const SizedBox(height: 12),
          options[1],
        ]);
      }),
      if (!allowOnline) ...[
        const SizedBox(height: 12),
        const Text('Modo de demostración · No se realizan cobros online.',
          style: TextStyle(color: Color(0xFF776D78), fontSize: 13)),
      ],
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: onContinue,
        icon: const Icon(Icons.arrow_forward_rounded),
        label: const Text('Revisar mi reserva'),
      ),
    ],
  );
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    required this.selected, required this.onTap, required this.icon,
    required this.title, required this.description, required this.caption,
  });

  final bool selected;
  final VoidCallback onTap;
  final IconData icon;
  final String title;
  final String description;
  final String caption;

  @override
  Widget build(BuildContext context) {
    const plum = Color(0xFF2B1029);
    const accent = Color(0xFF76546F);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? const Color(0xFFF5EBF1) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: selected ? accent : const Color(0xFFE5DCE3),
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 48, height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEADDE7),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, color: accent),
                  ),
                  const Spacer(),
                  Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: selected ? plum : accent),
                ]),
                const SizedBox(height: 20),
                Text(title, style: const TextStyle(color: plum,
                  fontWeight: FontWeight.w600, fontSize: 21)),
                const SizedBox(height: 8),
                Text(description, style: const TextStyle(
                  color: Color(0xFF776D78), height: 1.5)),
                const SizedBox(height: 16),
                Text(caption, style: const TextStyle(
                  color: accent, letterSpacing: 1, fontWeight: FontWeight.w700, fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
