import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/media_access.dart';
import 'verification_layout.dart';
import '../../core/app_palette.dart';
import '../../core/captain_locale.dart';
import '../../core/widgets/welcome_layout.dart';
import 'package:file_selector/file_selector.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/captain_api.dart';

const _blue = AppPalette.navy;
const _teal = Color(0xFF60BFC4);
const _uploadRadius = BorderRadius.all(Radius.circular(15));

class KycScreen extends StatefulWidget {
  const KycScreen({super.key});
  @override
  State<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends State<KycScreen> {
  final Map<int, XFile> _files = {};
  final Map<int, XFile> _backFiles = {};
  final Map<int, String> _uploadedIds = {};
  final Map<int, String> _backUploadedIds = {};
  bool _saving = false;
  String? _error;
  Future<void> _submit() async {
    if (_saving) return;
    final api = CaptainApi.instance;
    if (!api.enabled) {
      Navigator.of(context).pushNamed('/vehicle');
      return;
    }
    if (_files.length != 4 || _backFiles.length != 3) {
      setState(
        () =>
            _error = 'Select the front and back of each document and a selfie.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      const kinds = ['identity', 'licence', 'vehicle_rc', 'selfie'];
      const backKinds = ['identity_back', 'licence_back', 'vehicle_rc_back'];
      final ids = <String>[];
      final backIds = <String>[];
      for (var i = 0; i < kinds.length; i++) {
        final file = _files[i]!;
        final id =
            _uploadedIds[i] ??
            await api.uploadKycDocument(
              kinds[i],
              await file.readAsBytes(),
              file.name,
            );
        _uploadedIds[i] = id;
        ids.add(id);
        if (i < backKinds.length) {
          final backFile = _backFiles[i]!;
          final backId =
              _backUploadedIds[i] ??
              await api.uploadKycDocument(
                backKinds[i],
                await backFile.readAsBytes(),
                backFile.name,
              );
          _backUploadedIds[i] = backId;
          backIds.add(backId);
        }
      }
      await api.request('PUT', '/captain/kyc', {
        'identityId': ids[0],
        'licenceId': ids[1],
        'vehicleRcId': ids[2],
        'selfieId': ids[3],
        'identityBackId': backIds[0],
        'licenceBackId': backIds[1],
        'vehicleRcBackId': backIds[2],
      });
      if (mounted) Navigator.of(context).pushNamed('/vehicle');
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static const titles = [
    'Identity Proof',
    'Driving Licence',
    'Vehicle RC',
    'Selfie Verification',
  ];
  static const details = [
    'Aadhaar / Voter ID',
    'Upload your licence',
    'Registration certificate',
    'Capture and verify your face',
  ];
  static const icons = [
    Icons.description,
    Icons.badge,
    Icons.two_wheeler,
    Icons.photo_camera,
  ];
  Future<void> _open(int index) async {
    Future<void> pickSide(bool back) async {
      final file = await Navigator.of(context).push<XFile>(
        welcomeRoute<XFile>(
          builder: (_) => _DocumentPage(
            title: index == 3
                ? titles[index]
                : '${titles[index]} — ${back ? 'Back' : 'Front'}',
            index: index,
            initial: back ? _backFiles[index] : _files[index],
          ),
        ),
      );
      if (mounted && file != null) {
        setState(() {
          if (back) {
            _backFiles[index] = file;
            _backUploadedIds.remove(index);
          } else {
            _files[index] = file;
            _uploadedIds.remove(index);
          }
        });
      }
    }

    if (index == 3) return pickSide(false);
    if (!_files.containsKey(index)) {
      await pickSide(false);
      if (mounted &&
          _files.containsKey(index) &&
          !_backFiles.containsKey(index)) {
        await pickSide(true);
      }
    } else if (!_backFiles.containsKey(index)) {
      await pickSide(true);
    } else {
      final back = await showModalBottomSheet<bool>(
        context: context,
        builder: (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Replace front image'),
                onTap: () => Navigator.pop(sheet, false),
              ),
              ListTile(
                title: const Text('Replace back image'),
                onTap: () => Navigator.pop(sheet, true),
              ),
            ],
          ),
        ),
      );
      if (back != null && mounted) await pickSide(back);
    }
  }

  @override
  Widget build(BuildContext context) => VerificationLayout(
    files: _files.map((key, value) => MapEntry(key, value.name)),
    imageFiles: _files,
    backImageFiles: _backFiles,
    backFiles: _backFiles.map((key, value) => MapEntry(key, value.name)),
    requiresBack: true,
    titles: titles,
    details: details,
    icons: icons,
    saving: _saving,
    error: _error,
    onOpen: _open,
    onSubmit: _submit,
  );
}

class _DocumentPage extends StatefulWidget {
  const _DocumentPage({required this.title, required this.index, this.initial});
  final String title;
  final int index;
  final XFile? initial;
  @override
  State<_DocumentPage> createState() => _DocumentPageState();
}

class _DocumentPageState extends State<_DocumentPage> {
  XFile? _file;
  int _size = 0;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _file = widget.initial;
    if (_file != null) _readSize();
  }

  Future<void> _readSize() async {
    final size = await _file!.length();
    if (mounted) setState(() => _size = size);
  }

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String? source = 'camera';
      if (widget.index != 3) {
        source = await showModalBottomSheet<String>(
          context: context,
          builder: (sheet) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Take photo with camera'),
                  onTap: () => Navigator.pop(sheet, 'camera'),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from gallery'),
                  onTap: () => Navigator.pop(sheet, 'gallery'),
                ),
                ListTile(
                  leading: const Icon(Icons.folder_open),
                  title: const Text('Choose image or PDF file'),
                  onTap: () => Navigator.pop(sheet, 'file'),
                ),
              ],
            ),
          ),
        );
        if (!mounted || source == null) return;
      }
      final file = source == 'camera'
          ? await ImagePicker().pickImage(
              source: ImageSource.camera,
              preferredCameraDevice: widget.index == 3
                  ? CameraDevice.front
                  : CameraDevice.rear,
              imageQuality: 85,
              maxWidth: 1800,
              maxHeight: 1800,
              requestFullMetadata: false,
            )
          : source == 'gallery'
          ? await ImagePicker().pickImage(
              source: ImageSource.gallery,
              imageQuality: 85,
              maxWidth: 1800,
              maxHeight: 1800,
              requestFullMetadata: false,
            )
          : await openFile(
              acceptedTypeGroups: [
                const XTypeGroup(
                  label: 'Documents',
                  extensions: ['jpg', 'jpeg', 'png', 'pdf'],
                  mimeTypes: ['image/jpeg', 'image/png', 'application/pdf'],
                  uniformTypeIdentifiers: [
                    'public.jpeg',
                    'public.png',
                    'com.adobe.pdf',
                  ],
                ),
              ],
            );
      if (file == null) return;
      final size = await file.length();
      if (!mounted) return;
      if (size == 0 || size > 5 * 1024 * 1024) {
        setState(() => _error = 'Choose a valid file smaller than 5 MB.');
      } else {
        setState(() {
          _file = file;
          _size = size;
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        if (isMediaPermissionError(error)) await showMediaAccessHelp(context);
        if (mounted) {
          setState(
            () => _error =
                'Could not access the image. Check permissions and try again.',
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = widget.index == 3
              ? 'Could not open the camera. Please check access and try again.'
              : 'Could not open the file. Please check access and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSelfie = widget.index == 3;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  return Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 2, top: 5),
                          child: BackButton(color: Colors.black),
                        ),
                      ),
                      SizedBox(height: width * .064),
                      Image.asset(
                        'assets/images/kyc/secure_document_upload.png',
                        width: width * .76,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                      SizedBox(height: width * .092),
                      CaptainText(
                        widget.index == 0 ? 'Aadhaar Card' : widget.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(
                        width: width * .43,
                        height: 2.5,
                        child: const ColoredBox(color: _teal),
                      ),
                      const SizedBox(height: 16),
                      CaptainText(
                        isSelfie
                            ? 'Take a clear selfie to\nverify your identity.'
                            : 'Upload document below',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 13),
                      SizedBox(
                        width: width * .74,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CustomPaint(
                              foregroundPainter: const _DashedBorder(),
                              child: Material(
                                color: const Color(0xFFE6F4F5),
                                borderRadius: _uploadRadius,
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: _busy ? null : _pick,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: width * .445,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          isSelfie
                                              ? Icons.add_a_photo_outlined
                                              : Icons.cloud_upload_outlined,
                                          size: 34,
                                          color: Colors.black,
                                        ),
                                        const SizedBox(height: 12),
                                        DecoratedBox(
                                          decoration: const ShapeDecoration(
                                            color: _teal,
                                            shape: StadiumBorder(),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 28,
                                              vertical: 6,
                                            ),
                                            child: CaptainText(
                                              _busy
                                                  ? 'Opening?'
                                                  : isSelfie
                                                  ? 'Capture Selfie'
                                                  : 'Upload here',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text.rich(
                              TextSpan(
                                children: [
                                  const TextSpan(
                                    text: '*',
                                    style: TextStyle(color: Colors.red),
                                  ),
                                  TextSpan(
                                    text: context.tr(
                                      isSelfie
                                          ? 'Supported format : JPG'
                                          : 'Supported format : JPG, PDF, PNG',
                                    ),
                                  ),
                                ],
                              ),
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (_file != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    6,
                                    2,
                                    6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F9FC),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 42,
                                        height: 42,
                                        child:
                                            _file!.name.toLowerCase().endsWith(
                                              '.pdf',
                                            )
                                            ? const Icon(
                                                Icons.picture_as_pdf_outlined,
                                                color: _blue,
                                                size: 32,
                                              )
                                            : ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                child: FutureBuilder(
                                                  future: _file!.readAsBytes(),
                                                  builder:
                                                      (
                                                        context,
                                                        snapshot,
                                                      ) => snapshot.hasData
                                                      ? Image.memory(
                                                          snapshot.data!,
                                                          fit: BoxFit.cover,
                                                        )
                                                      : const Icon(
                                                          Icons.image_outlined,
                                                          color: _blue,
                                                        ),
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            CaptainText(
                                              _file!.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            CaptainText(
                                              '${(_size / (1024 * 1024)).toStringAsFixed(1)} MB',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.blueGrey,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: context.tr('Remove file'),
                                        onPressed: () =>
                                            setState(() => _file = null),
                                        icon: const Icon(Icons.close),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: CaptainText(
                                  _error!,
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(height: width * .105),
                      SizedBox(
                        width: width * .6,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _teal,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 42),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: _busy
                              ? null
                              : () {
                                  if (_file == null) {
                                    setState(
                                      () => _error =
                                          'Please select a file to continue.',
                                    );
                                  } else {
                                    Navigator.of(context).pop(_file);
                                  }
                                },
                          child: const CaptainText(
                            'Continue',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.5),
          _uploadRadius.topLeft,
        ),
      );
    final paint = Paint()
      ..color = const Color(0xFF55C7CE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
