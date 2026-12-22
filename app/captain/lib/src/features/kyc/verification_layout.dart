import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import '../../core/captain_locale.dart';

class VerificationLayout extends StatelessWidget {
  const VerificationLayout({
    super.key,
    required this.files,
    this.imageFiles = const {},
    this.backImageFiles = const {},
    this.backFiles = const {},
    this.requiresBack = false,
    required this.titles,
    required this.details,
    required this.icons,
    required this.saving,
    required this.error,
    required this.onOpen,
    required this.onSubmit,
  });

  final Map<int, String> files;
  final Map<int, XFile> imageFiles;
  final Map<int, XFile> backImageFiles;
  final Map<int, String> backFiles;
  final bool requiresBack;
  final List<String> titles, details;
  final List<IconData> icons;
  final bool saving;
  final String? error;
  final ValueChanged<int> onOpen;
  final VoidCallback onSubmit;
  static const accent = Color(0xFF00A5BC);

  BoxDecoration get card => BoxDecoration(
    color: const Color(0xFFF9FBFF),
    borderRadius: BorderRadius.circular(17),
    border: Border.all(color: const Color(0xFFEAF0F7)),
    boxShadow: const [
      BoxShadow(color: Color(0x142C597C), blurRadius: 7, offset: Offset(0, 3)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final completed = files.keys
        .where(
          (index) =>
              !requiresBack || index == 3 || backFiles.containsKey(index),
        )
        .length;
    final progress = completed / titles.length;
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFF),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            return SizedBox(
                              height: width * .5,
                              child: ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(32),
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.asset(
                                      'assets/images/kyc/document_verification_header.png',
                                      fit: BoxFit.cover,
                                    ),
                                    Positioned(
                                      left: 22,
                                      top: width * .14,
                                      width: width * .44,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          CaptainText(
                                            'Document Verification',
                                            style: TextStyle(
                                              color: const Color(0xFF087889),
                                              fontSize: width < 360 ? 20 : 25,
                                              height: 1.05,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 9),
                                          CaptainText(
                                            'Upload your documents to verify your identity and start riding.',
                                            style: TextStyle(
                                              color: const Color(0xFF435469),
                                              fontSize: width < 360 ? 11 : 13,
                                              height: 1.25,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Positioned(
                                      left: 16,
                                      top: 0,
                                      child: Material(
                                        color: Colors.white,
                                        elevation: 3,
                                        shadowColor: const Color(0x33458799),
                                        shape: const CircleBorder(),
                                        child: IconButton(
                                          constraints:
                                              const BoxConstraints.tightFor(
                                                width: 38,
                                                height: 38,
                                              ),
                                          padding: EdgeInsets.zero,
                                          tooltip: context.tr('Back'),
                                          icon: const Icon(
                                            Icons.arrow_back,
                                            color: Color(0xFF008D9F),
                                            size: 23,
                                          ),
                                          onPressed: saving
                                              ? null
                                              : () => Navigator.of(
                                                  context,
                                                ).maybePop(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(17, 10, 17, 0),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(11),
                                decoration: card,
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 58,
                                      height: 58,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          SizedBox.expand(
                                            child: CircularProgressIndicator(
                                              value: progress,
                                              strokeWidth: 8,
                                              backgroundColor: const Color(
                                                0xFFD9E0EA,
                                              ),
                                              color: accent,
                                            ),
                                          ),
                                          Text(
                                            '${(progress * 100).round()}%',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 19),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const CaptainText(
                                            'Verification Progress',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '$completed of 4 documents selected',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF586174),
                                            ),
                                          ),
                                          const SizedBox(height: 7),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: progress,
                                              minHeight: 8,
                                              color: accent,
                                              backgroundColor: const Color(
                                                0xFFDDE5F0,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              for (
                                var index = 0;
                                index < titles.length;
                                index++
                              )
                                documentCard(index),
                              if (error != null)
                                Text(
                                  error!,
                                  style: const TextStyle(color: Colors.red),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00A6BB), Color(0xFF008CA6)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: saving ? null : onSubmit,
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 28,
                            child: Icon(Icons.verified_user_outlined, size: 25),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: CaptainText(
                              saving ? 'Uploading…' : 'Verify & Continue',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const SizedBox(
                            width: 28,
                            child: Icon(Icons.arrow_forward, size: 23),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget documentCard(int index) {
    final selected =
        files.containsKey(index) &&
        (!requiresBack || index == 3 || backFiles.containsKey(index));
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Container(
        decoration: card,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: saving ? null : () => onOpen(index),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F6F6),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child:
                        imageFiles[index] == null ||
                            imageFiles[index]!.name.toLowerCase().endsWith(
                              '.pdf',
                            )
                        ? Icon(
                            icons[index],
                            size: 30,
                            color: const Color(0xFF009AA9),
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: FutureBuilder(
                              future: imageFiles[index]!.readAsBytes(),
                              builder: (context, snapshot) => snapshot.hasData
                                  ? Image.memory(
                                      snapshot.data!,
                                      fit: BoxFit.cover,
                                    )
                                  : Icon(
                                      icons[index],
                                      size: 30,
                                      color: const Color(0xFF009AA9),
                                    ),
                            ),
                          ),
                  ),
                  if (backImageFiles[index] != null) ...[
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 40,
                      height: 44,
                      child:
                          backImageFiles[index]!.name.toLowerCase().endsWith(
                            '.pdf',
                          )
                          ? const Icon(
                              Icons.picture_as_pdf_outlined,
                              color: accent,
                            )
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: FutureBuilder(
                                future: backImageFiles[index]!.readAsBytes(),
                                builder: (context, snapshot) => snapshot.hasData
                                    ? Image.memory(
                                        snapshot.data!,
                                        fit: BoxFit.cover,
                                      )
                                    : const Icon(
                                        Icons.image_outlined,
                                        color: accent,
                                      ),
                              ),
                            ),
                    ),
                  ],
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CaptainText(
                          titles[index],
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        CaptainText(
                          files[index] == null
                              ? details[index]
                              : requiresBack &&
                                    index != 3 &&
                                    !backFiles.containsKey(index)
                              ? 'Front selected • upload back image'
                              : requiresBack && index != 3
                              ? 'Front and back selected'
                              : files[index]!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.15,
                            color: Color(0xFF586174),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    onPressed: saving ? null : () => onOpen(index),
                    icon: Icon(
                      selected
                          ? Icons.check_circle_outline
                          : index == 3
                          ? Icons.camera_alt_outlined
                          : Icons.cloud_upload_outlined,
                      size: 19,
                    ),
                    label: CaptainText(
                      selected
                          ? 'Selected'
                          : index == 3
                          ? 'Capture'
                          : 'Upload',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
