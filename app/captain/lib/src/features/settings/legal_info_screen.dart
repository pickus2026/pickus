import 'package:flutter/material.dart';
import '../../core/captain_locale.dart';

class LegalInfoScreen extends StatelessWidget {
  const LegalInfoScreen({super.key, required this.disclaimer});
  final bool disclaimer;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: CaptainText(disclaimer ? 'Disclaimer' : 'Privacy policy'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: disclaimer ? _disclaimer(context) : _privacy(context),
    ),
  );

  List<Widget> _privacy(BuildContext context) => [
    _section(
      context,
      'About this policy',
      'Rydo Rider uses personal information to register riders, verify eligibility, offer deliveries, track active orders, provide support, and manage earnings. This in-app summary will be updated when the service operator publishes its final privacy policy.',
    ),
    _section(
      context,
      'Information we collect',
      'We collect account and contact details, vehicle details, front and back verification documents and selfie, location and accuracy while using delivery features, order activity, support messages, notification tokens, and bank account details provided for payouts.',
    ),
    _section(
      context,
      'Location and permissions',
      'Location supports nearby order matching, navigation, arrival confirmation, and active delivery updates. Location updates can be delayed by GPS, network, device settings, or app state. Camera and photos support document uploads. Notifications support order alerts. The optional floating logo uses the display-over-other-apps permission.',
    ),
    _section(
      context,
      'Sharing',
      'Authorised administrators can review rider records and verification documents. Relevant delivery partners may receive assigned rider details, delivery progress, and location during an active order. Hosting, maps, notifications, and email providers process data needed to run these features.',
    ),
    _section(
      context,
      'Retention and account deletion',
      'You can request account deletion in the app. Some delivery and financial records may need to be retained for legal, accounting, or dispute purposes. Uninstalling the app does not delete your account.',
    ),
    _section(
      context,
      'Questions',
      'Use Help & support in the app for privacy questions or requests. The service operator will publish its legal identity, privacy contact, and retention schedule in the final policy.',
    ),
  ];

  List<Widget> _disclaimer(BuildContext context) => [
    _section(
      context,
      'Delivery information',
      'Order details and addresses may come from delivery partners or customers. Check the destination and package information before pickup and report discrepancies through support.',
    ),
    _section(
      context,
      'Maps and road safety',
      'Routes, distances, estimated times, and tracking positions can be delayed or inaccurate. Follow road signs and traffic laws. Stop safely before using the app.',
    ),
    _section(
      context,
      'Medical deliveries',
      'The app coordinates deliveries. It does not provide medical advice or emergency services. Prescription validation, dispensing, and clinical advice belong to the responsible authorised provider.',
    ),
    _section(
      context,
      'Earnings and payouts',
      'Displayed earnings depend on completed orders and applicable rider terms. Bank processing and disputes can affect payout timing. Test or demo orders do not create a payment entitlement unless separately agreed.',
    ),
    _section(
      context,
      'Availability',
      'Order availability, notifications, maps, and live tracking depend on network, device, and external services. Contact Help & support if an order or payment appears incorrect.',
    ),
  ];

  Widget _section(BuildContext context, String title, String body) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CaptainText(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 7),
        CaptainText(body),
      ],
    ),
  );
}
