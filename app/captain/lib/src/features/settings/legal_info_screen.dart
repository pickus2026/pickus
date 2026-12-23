import 'package:flutter/material.dart';
import '../../core/captain_api.dart';
import '../../core/captain_locale.dart';

class LegalInfoScreen extends StatefulWidget {
  const LegalInfoScreen({super.key, required this.disclaimer});
  final bool disclaimer;
  @override
  State<LegalInfoScreen> createState() => _LegalInfoScreenState();
}

class _LegalInfoScreenState extends State<LegalInfoScreen> {
  late Future<List<Map<String, dynamic>>> documents = loadLegalDocuments();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: CaptainText(widget.disclaimer ? 'Disclaimer' : 'Privacy policy'),
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: documents,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Could not load this document. Check your connection.',
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => documents = loadLegalDocuments()),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }
        final id = widget.disclaimer ? 'disclaimer' : 'privacy';
        final matches = (snapshot.data ?? []).where(
          (d) => d['id'] == id && d['visible'] == true,
        );
        if (matches.isEmpty) {
          return const Center(
            child: Text('This document is currently unavailable.'),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SelectableText(
            '${matches.first['content']}',
            style: const TextStyle(fontSize: 16, height: 1.6),
          ),
        );
      },
    ),
  );
}
